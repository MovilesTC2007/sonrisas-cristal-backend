-- POSTGRESQL
-- This are the Functions and Procedures divided by tables
CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- AUTHORIZATION RESOURCES (facts the policy needs)

DROP FUNCTION IF EXISTS get_user_resource(UUID);
CREATE FUNCTION get_user_resource(p_user_id UUID)
RETURNS TABLE (user_id UUID, role TEXT, daycare_id UUID)
LANGUAGE sql AS $$
    -- is_active = TRUE here means a deactivated user's existing JWT stops
    -- working on its very next request instead of staying valid until it expires.
    SELECT u.user_id, r.description, u.daycare_id
    FROM users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id AND u.is_active = TRUE;
$$;

-- Persistent replacement for the in-memory logout blacklist.
CREATE OR REPLACE FUNCTION revoke_jwt(p_jti TEXT, p_expires_at TIMESTAMPTZ)
RETURNS VOID
LANGUAGE sql AS $$
    INSERT INTO revoked_token (jti, expires_at) VALUES (p_jti, p_expires_at)
    ON CONFLICT (jti) DO NOTHING;
$$;

CREATE OR REPLACE FUNCTION is_jwt_revoked(p_jti TEXT)
RETURNS BOOLEAN
LANGUAGE sql AS $$
    SELECT EXISTS (
        SELECT 1 FROM revoked_token WHERE jti = p_jti AND expires_at > now()
    );
$$;

CREATE OR REPLACE FUNCTION get_daycare_resource(p_daycare_id UUID)
RETURNS TABLE (daycare_id UUID)
LANGUAGE sql AS $$
    SELECT d.daycare_id FROM daycare d WHERE d.daycare_id = p_daycare_id;
$$;

DROP FUNCTION IF EXISTS get_area_resource(UUID);
CREATE FUNCTION get_area_resource(p_area_id UUID)
RETURNS TABLE (daycare_id UUID)
LANGUAGE sql AS $$
    SELECT a.daycare_id FROM area a WHERE a.area_id = p_area_id;
$$;

DROP FUNCTION IF EXISTS get_invitation_code_resource(UUID);
CREATE FUNCTION get_invitation_code_resource(p_code_id UUID)
RETURNS TABLE (daycare_id UUID)
LANGUAGE sql AS $$
    SELECT c.daycare_id FROM invitation_code c WHERE c.code_id = p_code_id;
$$;

DROP FUNCTION IF EXISTS get_request_resource(UUID);
CREATE FUNCTION get_request_resource(p_request_id UUID)
RETURNS TABLE (user_id UUID, daycare_id UUID)
LANGUAGE sql AS $$
    SELECT r.user_id, u.daycare_id
    FROM requests r JOIN users u ON u.user_id = r.user_id
    WHERE r.request_id = p_request_id;
$$;

DROP FUNCTION IF EXISTS get_shift_resource(UUID);
CREATE FUNCTION get_shift_resource(p_shift_id UUID)
RETURNS TABLE (user_id UUID, daycare_id UUID)
LANGUAGE sql AS $$
    SELECT s.user_id, a.daycare_id
    FROM shift s JOIN area a ON a.area_id = s.area_id
    WHERE s.shift_id = p_shift_id;
$$;

DROP FUNCTION IF EXISTS get_attendance_resource(UUID);
CREATE FUNCTION get_attendance_resource(p_attendance_id UUID)
RETURNS TABLE (user_id UUID, daycare_id UUID)
LANGUAGE sql AS $$
    SELECT t.user_id, a.daycare_id
    FROM attendance t
    JOIN shift s ON s.shift_id = t.shift_id
    JOIN area a ON a.area_id = s.area_id
    WHERE t.attendance_id = p_attendance_id;
$$;

DROP FUNCTION IF EXISTS get_personnel_history_resource(UUID);
CREATE FUNCTION get_personnel_history_resource(p_personnel_history_id UUID)
RETURNS TABLE (user_id UUID, daycare_id UUID)
LANGUAGE sql AS $$
    SELECT h.user_id, u.daycare_id
    FROM personnel_history h JOIN users u ON u.user_id = h.user_id
    WHERE h.personnel_history_id = p_personnel_history_id;
$$;



-- ROLES

-- obtain the role name by its ID
CREATE OR REPLACE FUNCTION get_roles_description(p_role_id UUID)
RETURNS TEXT
LANGUAGE sql AS $$
    SELECT description FROM roles WHERE role_id = p_role_id;
$$;


-- POSITIONS

-- obtain the position name by its ID
CREATE OR REPLACE FUNCTION get_position_description(p_position_id UUID)
RETURNS TEXT
LANGUAGE sql AS $$
    SELECT description FROM positions WHERE position_id = p_position_id;
$$;

CREATE OR REPLACE FUNCTION get_positions()
RETURNS TABLE (position_id UUID, description TEXT)
LANGUAGE sql AS $$
    SELECT p.position_id, p.description
    FROM positions p
    ORDER BY p.description;
$$;


-- DAYCARE

-- get daycare data by its ID, including the daycare_id and its geolocation
-- (needed by the app to validate attendance within range -- issue #30)
DROP FUNCTION IF EXISTS get_daycare_by_id(UUID);
CREATE FUNCTION get_daycare_by_id(p_daycare_id UUID)
RETURNS TABLE (daycare_id UUID, name TEXT, address TEXT, low_delay INT, medium_delay INT, absence INT,
               latitude NUMERIC, longitude NUMERIC, geofence_radius_meters INT)
LANGUAGE sql AS $$
    SELECT d.daycare_id, d.name, d.address, d.low_delay, d.medium_delay, d.absence,
           d.latitude, d.longitude, d.geofence_radius_meters
    FROM daycare d WHERE d.daycare_id = p_daycare_id;
$$;

-- list every daycare with its geolocation and a coverage snapshot
-- (required_staff = sum of area minimums, active_personnel = active users).
-- Used by the direccion "Estancias" screen (issue #30).
CREATE OR REPLACE FUNCTION get_all_daycares()
RETURNS TABLE (daycare_id UUID, name TEXT, address TEXT, latitude NUMERIC, longitude NUMERIC,
               geofence_radius_meters INT, required_staff INT, active_personnel INT)
LANGUAGE sql AS $$
    SELECT d.daycare_id, d.name, d.address, d.latitude, d.longitude, d.geofence_radius_meters,
           COALESCE((SELECT SUM(a.minimum_active_staff) FROM area a WHERE a.daycare_id = d.daycare_id), 0)::INT,
           (SELECT COUNT(*) FROM users u WHERE u.daycare_id = d.daycare_id AND u.is_active = TRUE)::INT
    FROM daycare d
    ORDER BY d.name;
$$;

-- Minimal catalog used by encargados to choose a transfer destination.
CREATE OR REPLACE FUNCTION get_transfer_daycares()
RETURNS TABLE (daycare_id UUID, name TEXT)
LANGUAGE sql AS $$
    SELECT d.daycare_id, d.name
    FROM daycare d
    ORDER BY d.name;
$$;

-- create a daycare; geolocation is optional (defaults keep old 5-arg callers working)
DROP FUNCTION IF EXISTS add_daycare(TEXT, TEXT, INT, INT, INT);
CREATE FUNCTION add_daycare(p_name TEXT, p_address TEXT, p_low_delay INT, p_medium_delay INT, p_absence INT,
                            p_latitude NUMERIC DEFAULT NULL, p_longitude NUMERIC DEFAULT NULL,
                            p_geofence_radius_meters INT DEFAULT 150)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO daycare (name, address, low_delay, medium_delay, absence, latitude, longitude, geofence_radius_meters)
    VALUES (p_name, p_address, p_low_delay, p_medium_delay, p_absence, p_latitude, p_longitude, COALESCE(p_geofence_radius_meters, 150))
    RETURNING daycare_id;
$$;

-- modify a daycare; a NULL geolocation argument keeps the stored value (COALESCE)
DROP FUNCTION IF EXISTS modify_daycare(UUID, TEXT, TEXT, INT, INT, INT);
CREATE FUNCTION modify_daycare(p_daycare_id UUID, p_name TEXT, p_address TEXT, p_low_delay INT, p_medium_delay INT, p_absence INT,
                               p_latitude NUMERIC DEFAULT NULL, p_longitude NUMERIC DEFAULT NULL,
                               p_geofence_radius_meters INT DEFAULT NULL)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE daycare SET name = p_name, address = p_address, low_delay = p_low_delay,
           medium_delay = p_medium_delay, absence = p_absence,
           latitude = COALESCE(p_latitude, latitude),
           longitude = COALESCE(p_longitude, longitude),
           geofence_radius_meters = COALESCE(p_geofence_radius_meters, geofence_radius_meters)
    WHERE daycare_id = p_daycare_id
    RETURNING daycare_id;
$$;

-- get the IDs of the active users of a daycare by its ID
CREATE OR REPLACE FUNCTION get_active_personnel(p_daycare_id UUID)
RETURNS TABLE (user_id UUID)
LANGUAGE sql AS $$
    SELECT u.user_id FROM users u WHERE u.daycare_id = p_daycare_id AND u.is_active = TRUE;
$$;


-- AREA

-- get an area info by its ID, including its 3 attributes (daycare id, name and minimum active staff)
CREATE OR REPLACE FUNCTION get_area_by_id(p_area_id UUID)
RETURNS TABLE (daycare_id UUID, name TEXT, minimum_active_staff INT)
LANGUAGE sql AS $$
    SELECT a.daycare_id, a.name, a.minimum_active_staff FROM area a WHERE a.area_id = p_area_id;
$$;

-- get the areas of a daycare by its ID, inclusing its ID, name and minimum active staff
CREATE OR REPLACE FUNCTION get_daycare_areas(p_daycare_id UUID)
RETURNS TABLE (area_id UUID, name TEXT, minimum_active_staff INT)
LANGUAGE sql AS $$
    SELECT a.area_id, a.name, a.minimum_active_staff FROM area a WHERE a.daycare_id = p_daycare_id;
$$;

-- get the IDs of the users in a specific area
CREATE OR REPLACE FUNCTION get_area_personnel(p_area_id UUID)
RETURNS TABLE (user_id UUID)
LANGUAGE sql AS $$
    SELECT DISTINCT s.user_id FROM shift s WHERE s.area_id = p_area_id;
$$;

-- create an area using the 3 arguments and getting back its new ID
CREATE OR REPLACE FUNCTION add_area(p_daycare_id UUID, p_name TEXT, p_minimum_active_staff INT)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO area (daycare_id, name, minimum_active_staff) VALUES (p_daycare_id, p_name, p_minimum_active_staff)
    RETURNING area_id;
$$;

-- modify an area replacing its attributes
CREATE OR REPLACE FUNCTION modify_area(p_area_id UUID, p_name TEXT, p_minimum_active_staff INT)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE area SET name = p_name, minimum_active_staff = p_minimum_active_staff WHERE area_id = p_area_id
    RETURNING area_id;
$$;


-- INVITATION CODE

-- create a new invitation code for a predefined name/lastname/role/position/is_active, generates a random 6 length code and returns it
CREATE OR REPLACE FUNCTION generate_invitation_code(
    p_daycare_id UUID, p_role_id UUID, p_position_id UUID,
    p_name TEXT, p_lastname TEXT, p_is_active BOOLEAN, p_expires_at TIMESTAMP
)
RETURNS TEXT
LANGUAGE plpgsql AS $$
DECLARE
    v_alphabet CONSTANT TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
    v_code TEXT;
    v_bytes BYTEA;
BEGIN
    FOR i IN 1..5 LOOP
        -- gen_random_bytes() (pgcrypto) generates cryptographically secure, unpredictable random data
        v_bytes := gen_random_bytes(6);
        v_code := '';
        FOR j IN 0..5 LOOP
            v_code := v_code || substr(v_alphabet, 1 + (get_byte(v_bytes, j) % length(v_alphabet)), 1);
        END LOOP;

        INSERT INTO invitation_code (daycare_id, role_id, position_id, name, lastname, is_active, expires_at, code)
        VALUES (p_daycare_id, p_role_id, p_position_id, p_name, p_lastname, p_is_active, p_expires_at, v_code)
        ON CONFLICT (code) DO NOTHING;

        IF FOUND THEN
            RETURN v_code;
        END IF;
    END LOOP;

    RAISE EXCEPTION 'Could not generate a unique code';
END;
$$;

-- USERS

-- get an user info by its ID, including daycare ID, name, last name, email, role ID, position ID, if its active and the last update date
CREATE OR REPLACE FUNCTION get_user_by_id(p_user_id UUID)
RETURNS TABLE (daycare_id UUID, name TEXT, lastname TEXT, email TEXT, role_id UUID, position_id UUID, is_active BOOLEAN, updated_at TIMESTAMPTZ)
LANGUAGE sql AS $$
    SELECT u.daycare_id, u.name, u.lastname, u.email, u.role_id, u.position_id, u.is_active, u.updated_at FROM users u WHERE u.user_id = p_user_id;
$$;

-- modify an user replacing its attributes
CREATE OR REPLACE FUNCTION modify_user(p_user_id UUID, p_daycare_id UUID, p_name TEXT, p_lastname TEXT, p_email TEXT, p_role_id UUID, p_position_id UUID, p_is_active BOOLEAN)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE users SET daycare_id = p_daycare_id, name = p_name, lastname = p_lastname, email = p_email, role_id = p_role_id, position_id = p_position_id, is_active = p_is_active WHERE user_id = p_user_id
    RETURNING user_id;
$$;

-- Move active staff, their current/future shifts, and the audit record atomically.
CREATE OR REPLACE FUNCTION transfer_personnel(
    p_user_id UUID,
    p_source_daycare_id UUID,
    p_destination_daycare_id UUID,
    p_destination_area_id UUID,
    p_changed_by UUID
)
RETURNS TABLE (user_id UUID, daycare_id UUID)
LANGUAGE plpgsql AS $$
DECLARE
    v_role TEXT;
    v_source_daycare_id UUID;
    v_source_name TEXT;
    v_destination_name TEXT;
    v_area_daycare_id UUID;
BEGIN
    SELECT r.description, u.daycare_id
    INTO v_role, v_source_daycare_id
    FROM users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id AND u.is_active = TRUE
    FOR UPDATE OF u;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Personal activo no encontrado';
    END IF;
    IF v_role <> 'staff' THEN
        RAISE EXCEPTION 'Solo se puede trasladar personal con rol staff';
    END IF;
    IF v_source_daycare_id <> p_source_daycare_id THEN
        RAISE EXCEPTION 'La estancia actual del personal cambió; vuelve a intentarlo';
    END IF;
    IF p_source_daycare_id = p_destination_daycare_id THEN
        RAISE EXCEPTION 'La estancia de destino debe ser diferente';
    END IF;

    SELECT d.name INTO v_source_name
    FROM daycare d
    WHERE d.daycare_id = p_source_daycare_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Estancia de origen no encontrada';
    END IF;

    SELECT d.name INTO v_destination_name
    FROM daycare d
    WHERE d.daycare_id = p_destination_daycare_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Estancia de destino no encontrada';
    END IF;

    SELECT a.daycare_id INTO v_area_daycare_id
    FROM area a
    WHERE a.area_id = p_destination_area_id;
    IF NOT FOUND OR v_area_daycare_id <> p_destination_daycare_id THEN
        RAISE EXCEPTION 'El área no pertenece a la estancia de destino';
    END IF;

    INSERT INTO shift (
        user_id, area_id, entry_hour, exit_hour, workday,
        valid_from, valid_until, is_active, request_id
    )
    SELECT
        s.user_id, p_destination_area_id, s.entry_hour, s.exit_hour, s.workday,
        GREATEST(COALESCE(s.valid_from, CURRENT_DATE), CURRENT_DATE),
        s.valid_until, s.is_active, s.request_id
    FROM shift s
    JOIN area a ON a.area_id = s.area_id
    WHERE s.user_id = p_user_id
      AND a.daycare_id = p_source_daycare_id
      AND s.is_active = TRUE
      AND (s.valid_until IS NULL OR s.valid_until >= CURRENT_DATE);

    UPDATE shift s
    SET valid_until = CASE
            WHEN s.valid_from IS NULL OR s.valid_from < CURRENT_DATE THEN CURRENT_DATE - 1
            ELSE s.valid_until
        END,
        is_active = FALSE,
        updated_at = now()
    FROM area a
    WHERE s.area_id = a.area_id
      AND s.user_id = p_user_id
      AND a.daycare_id = p_source_daycare_id
      AND s.is_active = TRUE
      AND (s.valid_until IS NULL OR s.valid_until >= CURRENT_DATE);

    UPDATE users
    SET daycare_id = p_destination_daycare_id, updated_at = now()
    WHERE users.user_id = p_user_id;

    INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
    VALUES (
        p_user_id,
        'Transferred',
        CURRENT_DATE,
        format('Transferencia de %s a %s (área destino %s)', v_source_name, v_destination_name, p_destination_area_id),
        p_changed_by
    );

    RETURN QUERY SELECT p_user_id, p_destination_daycare_id;
END;
$$;


-- REQUESTS

-- get the requests attributes by its id, this includes user id, type, status, date of creation, day of resolution, person who resolved it and notes
CREATE OR REPLACE FUNCTION get_request_by_id(p_request_id UUID)
RETURNS TABLE (user_id UUID, type types_of_requests, status status_of_requests, request_date TIMESTAMPTZ, resolved_at TIMESTAMPTZ, resolved_by UUID, notes TEXT)
LANGUAGE sql AS $$
    SELECT r.user_id, r.type, r.status, r.request_date, r.resolved_at, r.resolved_by, r.notes FROM requests r WHERE r.request_id = p_request_id;
$$;

-- get the requests from an specific user
CREATE OR REPLACE FUNCTION get_user_requests(p_user_id UUID)
RETURNS TABLE (request_id UUID)
LANGUAGE sql AS $$
    SELECT r.request_id FROM requests r WHERE r.user_id = p_user_id;
$$;

-- create a new request and attributes
CREATE OR REPLACE FUNCTION add_request(p_user_id UUID, p_type types_of_requests, p_status status_of_requests, p_request_date TIMESTAMPTZ, p_resolved_at TIMESTAMPTZ, p_resolved_by UUID, p_notes TEXT)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO requests (user_id, type, status, request_date, resolved_at, resolved_by, notes) VALUES (p_user_id, p_type, p_status, p_request_date, p_resolved_at, p_resolved_by, p_notes)
    RETURNING request_id;
$$;

-- resolve a request: set its status, resolution time, resolver and notes
CREATE OR REPLACE FUNCTION modify_request(p_request_id UUID, p_status status_of_requests, p_resolved_at TIMESTAMPTZ, p_resolved_by UUID, p_notes TEXT)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE requests SET status = p_status, resolved_at = p_resolved_at, resolved_by = p_resolved_by, notes = p_notes WHERE request_id = p_request_id
    RETURNING request_id;
$$;

-- SHIFT

-- create a new shift and attributes
CREATE OR REPLACE FUNCTION add_shift(p_user_id UUID, p_area_id UUID, p_entry_hour TIME, p_exit_hour TIME, p_workday SMALLINT, p_valid_from DATE, p_valid_until DATE, p_is_active BOOLEAN, p_request_id UUID)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO shift (user_id, area_id, entry_hour, exit_hour, workday, valid_from, valid_until, is_active, request_id) VALUES (p_user_id, p_area_id, p_entry_hour, p_exit_hour, p_workday, p_valid_from, p_valid_until, p_is_active, p_request_id)
    RETURNING shift_id;
$$;

-- modify a shift register with new attributes
CREATE OR REPLACE FUNCTION modify_shift(p_shift_id UUID, p_user_id UUID, p_area_id UUID, p_entry_hour TIME, p_exit_hour TIME, p_workday SMALLINT, p_valid_from DATE, p_valid_until DATE, p_is_active BOOLEAN, p_request_id UUID)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE shift SET user_id = p_user_id, area_id = p_area_id, entry_hour = p_entry_hour, exit_hour = p_exit_hour, workday = p_workday, valid_from = p_valid_from, valid_until = p_valid_until, is_active = p_is_active, request_id = p_request_id, updated_at = now() WHERE shift_id = p_shift_id
    RETURNING shift_id;
$$;

-- get a shift data by its id
CREATE OR REPLACE FUNCTION get_shift_data_by_id(p_shift_id UUID)
RETURNS TABLE (user_id UUID, area_id UUID, entry_hour TIME, exit_hour TIME, workday SMALLINT, valid_from DATE, valid_until DATE, is_active BOOLEAN, request_id UUID)
LANGUAGE sql AS $$
    SELECT s.user_id, s.area_id, s.entry_hour, s.exit_hour, s.workday, s.valid_from, s.valid_until, s.is_active, s.request_id FROM shift s WHERE s.shift_id = p_shift_id;
$$;

-- get an users current shift days, returns the ids of their shift
CREATE OR REPLACE FUNCTION get_user_current_shift_days(p_user_id UUID)
RETURNS TABLE (shift_id UUID)
LANGUAGE sql AS $$
    SELECT s.shift_id FROM shift s WHERE s.user_id = p_user_id AND s.is_active AND (s.valid_from IS NULL OR s.valid_from <= CURRENT_DATE) AND (s.valid_until IS NULL OR s.valid_until >= CURRENT_DATE) ORDER BY s.workday;
$$;

-- get users who are in shift in a certain datetime on the daycare
CREATE OR REPLACE FUNCTION get_users_in_shift_by_daycare(p_shift_time TIMESTAMPTZ, p_daycare_id UUID)
RETURNS TABLE (user_id UUID)
LANGUAGE sql AS $$
    SELECT DISTINCT s.user_id FROM shift s JOIN area a ON a.area_id = s.area_id
    WHERE a.daycare_id = p_daycare_id AND s.is_active
      AND s.workday = EXTRACT(DOW FROM p_shift_time)::smallint
      AND p_shift_time::time BETWEEN s.entry_hour AND s.exit_hour
      AND (s.valid_from IS NULL OR s.valid_from <= p_shift_time::date)
      AND (s.valid_until IS NULL OR s.valid_until >= p_shift_time::date);
$$;

-- get users who should be on an specific day on the daycare
CREATE OR REPLACE FUNCTION get_users_in_day_by_daycare(p_daycare_id UUID, p_date DATE)
RETURNS TABLE (user_id UUID)
LANGUAGE sql AS $$
    SELECT DISTINCT s.user_id FROM shift s JOIN area a ON a.area_id = s.area_id
    WHERE a.daycare_id = p_daycare_id AND s.is_active
      AND s.workday = EXTRACT(DOW FROM p_date)::smallint
      AND (s.valid_from IS NULL OR s.valid_from <= p_date)
      AND (s.valid_until IS NULL OR s.valid_until >= p_date);
$$;

CREATE OR REPLACE FUNCTION get_daycare_dashboard_staffing(p_daycare_id UUID, p_date DATE)
RETURNS TABLE (
    area_id UUID,
    area_name TEXT,
    minimum_active_staff INT,
    user_id UUID,
    user_name TEXT,
    user_lastname TEXT,
    entry_hour TIME,
    check_in TIMESTAMPTZ,
    attendance_status status_of_attendance
)
LANGUAGE sql STABLE AS $$
    SELECT a.area_id, a.name, a.minimum_active_staff,
           scheduled.user_id, scheduled.name, scheduled.lastname,
           scheduled.entry_hour, att.check_in, att.status
    FROM area a
    LEFT JOIN (
        SELECT s.shift_id, s.area_id, u.user_id, u.name, u.lastname, s.entry_hour
        FROM shift s
        JOIN users u ON u.user_id = s.user_id AND u.is_active
        JOIN roles r ON r.role_id = u.role_id AND lower(r.description) = 'staff'
        WHERE s.is_active
          AND s.workday = EXTRACT(DOW FROM p_date)::smallint
          AND (s.valid_from IS NULL OR s.valid_from <= p_date)
          AND (s.valid_until IS NULL OR s.valid_until >= p_date)
    ) scheduled ON scheduled.area_id = a.area_id
    LEFT JOIN attendance att
        ON att.shift_id = scheduled.shift_id
       AND att.attendance_date = p_date
    WHERE a.daycare_id = p_daycare_id
    ORDER BY a.name, scheduled.name, scheduled.lastname;
$$;


-- ATTENDANCE

-- get a specific user attendances, returns the IDs of the attendances
CREATE OR REPLACE FUNCTION get_user_attendances(p_user_id UUID)
RETURNS TABLE (attendance_id UUID)
LANGUAGE sql AS $$
    SELECT a.attendance_id FROM attendance a WHERE a.user_id = p_user_id ORDER BY a.attendance_date DESC;
$$;

CREATE OR REPLACE FUNCTION get_attendance_by_id(p_attendance_id UUID)
RETURNS TABLE (
    attendance_id UUID,
    user_id UUID,
    shift_id UUID,
    attendance_date DATE,
    check_in TIMESTAMPTZ,
    check_out TIMESTAMPTZ,
    status status_of_attendance,
    notes TEXT
)
LANGUAGE sql AS $$
    SELECT a.attendance_id, a.user_id, a.shift_id, a.attendance_date,
           a.check_in, a.check_out, a.status, a.notes
    FROM attendance a
    WHERE a.attendance_id = p_attendance_id;
$$;

-- register an attendance
-- If no status is sent, it is computed: Late when check_in is after the shift's entry_hour
-- plus the daycare's tolerance_minutes (in local time), Attended otherwise.
-- An explicit status (e.g. a manager's correction) is stored as given.
CREATE OR REPLACE FUNCTION add_attendance(p_user_id UUID, p_shift_id UUID, p_attendance_date DATE, p_check_in TIMESTAMPTZ, p_status status_of_attendance, p_notes TEXT, p_registered_by UUID, p_uuid TEXT)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO attendance (user_id, shift_id, attendance_date, check_in, status, notes, registered_by, uuid) VALUES (
        p_user_id, p_shift_id, p_attendance_date, p_check_in,
        COALESCE(p_status, (
            SELECT CASE
                WHEN p_check_in IS NULL THEN NULL
                WHEN (p_check_in AT TIME ZONE 'America/Monterrey')::time > s.entry_hour + make_interval(mins => d.tolerance_minutes) THEN 'Late'::status_of_attendance
                ELSE 'Attended'::status_of_attendance
            END
            FROM shift s JOIN area a ON a.area_id = s.area_id JOIN daycare d ON d.daycare_id = a.daycare_id
            WHERE s.shift_id = p_shift_id
        )),
        p_notes, p_registered_by, p_uuid)
    RETURNING attendance_id;
$$;

-- modify an attendance registry
CREATE OR REPLACE FUNCTION modify_attendance(p_attendance_id UUID, p_check_in TIMESTAMPTZ, p_check_out TIMESTAMPTZ, p_status status_of_attendance, p_notes TEXT)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE attendance SET check_in = p_check_in, check_out = p_check_out, status = p_status, notes = p_notes WHERE attendance_id = p_attendance_id
    RETURNING attendance_id;
$$;

-- get attendance in a daycare in the current shift, returns who are in the daycare now
CREATE OR REPLACE FUNCTION get_attendance_in_daycare_by_current_shift(p_daycare_id UUID, p_datetime TIMESTAMPTZ)
RETURNS TABLE (user_id UUID, name TEXT, lastname TEXT)
LANGUAGE sql AS $$
    SELECT DISTINCT u.user_id, u.name, u.lastname FROM attendance a
    JOIN shift s ON s.shift_id = a.shift_id
    JOIN area ar ON ar.area_id = s.area_id
    JOIN users u ON u.user_id = a.user_id
    WHERE ar.daycare_id = p_daycare_id AND a.attendance_date = p_datetime::date AND p_datetime::time BETWEEN s.entry_hour AND s.exit_hour AND a.check_in IS NOT NULL AND a.check_out IS NULL;
$$;

-- get attendance in an specific day on a daycare
CREATE OR REPLACE FUNCTION get_attendance_in_daycare_by_day(p_daycare_id UUID, p_date DATE)
RETURNS TABLE (user_id UUID, name TEXT, lastname TEXT)
LANGUAGE sql AS $$
    SELECT DISTINCT u.user_id, u.name, u.lastname FROM attendance a
    JOIN shift s ON s.shift_id = a.shift_id
    JOIN area ar ON ar.area_id = s.area_id
    JOIN users u ON u.user_id = a.user_id
    WHERE ar.daycare_id = p_daycare_id AND a.attendance_date = p_date AND a.check_in IS NOT NULL;
$$;


-- ATTENDANCE DETAILS (#33, RF-09)
-- Full attendance rows, including the name of whoever registered each one.

-- a user's attendance records in a date range, newest first
CREATE OR REPLACE FUNCTION get_user_attendance_details(p_user_id UUID, p_from DATE, p_to DATE)
RETURNS TABLE (attendance_id UUID, attendance_date DATE, check_in TIMESTAMPTZ, check_out TIMESTAMPTZ, status status_of_attendance, notes TEXT, registered_by UUID, registered_by_name TEXT)
LANGUAGE sql AS $$
    SELECT a.attendance_id, a.attendance_date, a.check_in, a.check_out, a.status, a.notes,
           a.registered_by, r.name || ' ' || r.lastname
    FROM attendance a
    JOIN users r ON r.user_id = a.registered_by
    WHERE a.user_id = p_user_id AND a.attendance_date BETWEEN p_from AND p_to
    ORDER BY a.attendance_date DESC;
$$;

-- every attendance record of a daycare on a day, with person, area and registrar
CREATE OR REPLACE FUNCTION get_daycare_attendance_details(p_daycare_id UUID, p_date DATE)
RETURNS TABLE (attendance_id UUID, user_id UUID, name TEXT, lastname TEXT, area_name TEXT, check_in TIMESTAMPTZ, check_out TIMESTAMPTZ, status status_of_attendance, registered_by UUID, registered_by_name TEXT)
LANGUAGE sql AS $$
    SELECT a.attendance_id, u.user_id, u.name, u.lastname, ar.name,
           a.check_in, a.check_out, a.status, a.registered_by, r.name || ' ' || r.lastname
    FROM attendance a
    JOIN shift s ON s.shift_id = a.shift_id
    JOIN area ar ON ar.area_id = s.area_id
    JOIN users u ON u.user_id = a.user_id
    JOIN users r ON r.user_id = a.registered_by
    WHERE ar.daycare_id = p_daycare_id AND a.attendance_date = p_date
    ORDER BY u.lastname, u.name;
$$;


-- PERSONNEL HISTORY

-- add a registry of personnel history
CREATE OR REPLACE FUNCTION add_personnel_history(p_user_id UUID, p_action TEXT, p_action_date DATE, p_notes TEXT, p_changed_by UUID)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by) VALUES (p_user_id, p_action, p_action_date, p_notes, p_changed_by)
    RETURNING personnel_history_id;
$$;

-- modify an specific registry
CREATE OR REPLACE FUNCTION modify_personnel_history(p_personnel_history_id UUID, p_action TEXT, p_action_date DATE, p_notes TEXT, p_changed_by UUID)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE personnel_history SET action = p_action, action_date = p_action_date, notes = p_notes, changed_by = p_changed_by WHERE personnel_history_id = p_personnel_history_id
    RETURNING personnel_history_id;
$$;

-- get personnel history data by its id, returns action, action date, notes and the person id who changed it
CREATE OR REPLACE FUNCTION get_personnel_history_by_id(p_personnel_history_id UUID)
RETURNS TABLE (action TEXT, action_date DATE, notes TEXT, changed_by UUID)
LANGUAGE sql AS $$
    SELECT ph.action, ph.action_date, ph.notes, ph.changed_by FROM personnel_history ph WHERE ph.personnel_history_id = p_personnel_history_id;
$$;

-- get an specific user history
CREATE OR REPLACE FUNCTION get_user_history(p_user_id UUID)
RETURNS TABLE (personnel_history_id UUID)
LANGUAGE sql AS $$
    SELECT ph.personnel_history_id FROM personnel_history ph WHERE ph.user_id = p_user_id ORDER BY ph.action_date DESC, ph.personnel_history_id DESC;
$$;

-- get the last registry of an user
CREATE OR REPLACE FUNCTION get_last_user_status(p_user_id UUID)
RETURNS UUID
LANGUAGE sql AS $$
    SELECT ph.personnel_history_id FROM personnel_history ph WHERE ph.user_id = p_user_id ORDER BY ph.action_date DESC, ph.personnel_history_id DESC LIMIT 1;
$$;

-- get the registry of an specific daycare
CREATE OR REPLACE FUNCTION get_daycare_personnel_history(p_daycare_id UUID)
RETURNS TABLE (personnel_history_id UUID)
LANGUAGE sql AS $$
    SELECT ph.personnel_history_id FROM personnel_history ph JOIN users u ON u.user_id = ph.user_id WHERE u.daycare_id = p_daycare_id ORDER BY ph.action_date DESC, ph.personnel_history_id DESC;
$$;

-- =====================================================================
-- REPORTES DE DIRECCION
-- Todo se calcula aqui; la app solo pinta.
-- Zona horaria de negocio: America/Monterrey.
-- Estados de una persona-dia: on_time | minor_delay | major_delay | absent | pending
-- =====================================================================

-- Fecha de "hoy" en la zona del negocio (no la de UTC del servidor).
CREATE OR REPLACE FUNCTION local_today()
RETURNS DATE
LANGUAGE sql STABLE AS $$
    SELECT (now() AT TIME ZONE 'America/Monterrey')::date;
$$;

-- Nivel de cobertura: complete si hay todos los requeridos, critical si hay menos del 70 %.
CREATE OR REPLACE FUNCTION coverage_level(p_present INT, p_required INT)
RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN p_required <= 0 OR p_present >= p_required THEN 'complete'
        WHEN p_present::numeric / p_required < 0.7 THEN 'critical'
        ELSE 'partial'
    END;
$$;

-- Una fila por persona con turno en cada dia del rango, con su estado ya clasificado.
--   absent       = fila Absent, o dia ya pasado sin ningun registro
--   pending      = hoy (o futuro) y todavia no hay registro
--   minor_delay  = Late con retraso <= medium_delay de la estancia
--   major_delay  = Late con retraso  > medium_delay de la estancia
--   on_time      = Attended / Left Early
-- raw_status, notes, entry_hour y minutes_late se usan en las exportaciones.
-- DROP previo: cambiar las columnas de salida no se puede con CREATE OR REPLACE.
DROP FUNCTION IF EXISTS report_person_days(DATE, DATE, UUID, UUID);
CREATE OR REPLACE FUNCTION report_person_days(
    p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL, p_user_id UUID DEFAULT NULL)
RETURNS TABLE (user_id UUID, daycare_id UUID, area_id UUID, work_date DATE,
               check_in TIMESTAMPTZ, check_out TIMESTAMPTZ, status TEXT,
               raw_status TEXT, notes TEXT, entry_hour TIME, minutes_late INT)
LANGUAGE sql STABLE AS $$
    SELECT s.user_id, ar.daycare_id, ar.area_id, days.d, att.check_in, att.check_out,
           CASE
               WHEN att.attendance_id IS NULL THEN
                   CASE WHEN days.d >= local_today() THEN 'pending' ELSE 'absent' END
               WHEN att.status = 'Absent' THEN 'absent'
               WHEN att.status = 'Late' THEN
                   CASE WHEN att.check_in IS NOT NULL
                         AND EXTRACT(EPOCH FROM (att.check_in
                               - ((days.d + s.entry_hour) AT TIME ZONE 'America/Monterrey'))) / 60
                             > dc.medium_delay
                        THEN 'major_delay' ELSE 'minor_delay' END
               ELSE 'on_time'
           END,
           att.status::text,
           att.notes,
           s.entry_hour,
           CASE WHEN att.check_in IS NOT NULL THEN
               GREATEST(0, (EXTRACT(EPOCH FROM (att.check_in
                   - ((days.d + s.entry_hour) AT TIME ZONE 'America/Monterrey'))) / 60)::int)
           END
    FROM (SELECT p_from + n AS d FROM generate_series(0, p_to - p_from) AS n) days
    JOIN shift s ON s.workday = EXTRACT(DOW FROM days.d)::smallint
                AND s.is_active
                AND (s.valid_from IS NULL OR s.valid_from <= days.d)
                AND (s.valid_until IS NULL OR s.valid_until >= days.d)
    JOIN users u ON u.user_id = s.user_id AND u.is_active
    JOIN area ar ON ar.area_id = s.area_id
    JOIN daycare dc ON dc.daycare_id = ar.daycare_id
    LEFT JOIN attendance att ON att.shift_id = s.shift_id AND att.attendance_date = days.d
    WHERE (p_daycare_id IS NULL OR ar.daycare_id = p_daycare_id)
      AND (p_user_id IS NULL OR s.user_id = p_user_id);
$$;

-- Cobertura por estancia en un rango de dias (suma de personas-dia).
--   required = suma de minimum_active_staff de sus areas, solo en los dias con turnos programados
CREATE OR REPLACE FUNCTION report_daycare_coverage(
    p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (daycare_id UUID, name TEXT, address TEXT,
               present INT, expected INT, required INT, level TEXT)
LANGUAGE sql STABLE AS $$
    WITH pd AS (SELECT * FROM report_person_days(p_from, p_to, p_daycare_id)),
    per_day AS (
        SELECT dc.daycare_id, days.d,
               COUNT(pd.user_id) FILTER (WHERE pd.status IN ('on_time', 'minor_delay', 'major_delay')) AS present,
               COUNT(pd.user_id) AS expected
        FROM (SELECT p_from + n AS d FROM generate_series(0, p_to - p_from) AS n) days
        CROSS JOIN daycare dc
        LEFT JOIN pd ON pd.daycare_id = dc.daycare_id AND pd.work_date = days.d
        WHERE p_daycare_id IS NULL OR dc.daycare_id = p_daycare_id
        GROUP BY dc.daycare_id, days.d
    ),
    req AS (
        SELECT a.daycare_id, SUM(a.minimum_active_staff)::int AS required
        FROM area a GROUP BY a.daycare_id
    ),
    tot AS (
        SELECT pdy.daycare_id,
               COALESCE(SUM(pdy.present), 0)::int AS present,
               COALESCE(SUM(pdy.expected), 0)::int AS expected,
               COALESCE(SUM(CASE WHEN pdy.expected > 0 THEN r.required ELSE 0 END), 0)::int AS required
        FROM per_day pdy
        LEFT JOIN req r ON r.daycare_id = pdy.daycare_id
        GROUP BY pdy.daycare_id
    )
    SELECT dc.daycare_id, dc.name, dc.address, t.present, t.expected, t.required,
           coverage_level(t.present, t.required)
    FROM daycare dc
    JOIN tot t ON t.daycare_id = dc.daycare_id;
$$;

-- % de faltas sobre las personas-dia ya "resueltas" (sin contar las pending).
-- Igual, pero NULL si en el rango no hubo turnos (fin de semana, dias futuros). Lo usan las graficas.
CREATE OR REPLACE FUNCTION report_absence_percent_or_null(
    p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS NUMERIC
LANGUAGE sql STABLE AS $$
    SELECT ROUND(
        100.0 * COUNT(*) FILTER (WHERE status = 'absent')
        / NULLIF(COUNT(*) FILTER (WHERE status <> 'pending'), 0), 1)
    FROM report_person_days(p_from, p_to, p_daycare_id);
$$;

CREATE OR REPLACE FUNCTION report_absence_percent(
    p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS NUMERIC
LANGUAGE sql STABLE AS $$
    SELECT COALESCE(report_absence_percent_or_null(p_from, p_to, p_daycare_id), 0);
$$;

-- Ausentismo de lunes a viernes de la semana que contiene p_ref (NULL = semana en curso).
-- Los dias que no han llegado van en null.
-- DROP previo: la version anterior no tenia parametro y dejaria la llamada ambigua.
DROP FUNCTION IF EXISTS report_weekly_absenteeism();
CREATE OR REPLACE FUNCTION report_weekly_absenteeism(p_ref DATE DEFAULT NULL)
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    SELECT jsonb_agg(jsonb_build_object(
               'day', v.label,
               'absence_percent', CASE WHEN w.monday + v.n > w.today THEN NULL
                                       ELSE report_absence_percent_or_null(w.monday + v.n, w.monday + v.n) END
           ) ORDER BY v.n)
    FROM (SELECT local_today() AS today,
                 COALESCE(p_ref, local_today())
                     - (EXTRACT(ISODOW FROM COALESCE(p_ref, local_today()))::int - 1) AS monday) w
    CROSS JOIN (VALUES (0, 'Lun'), (1, 'Mar'), (2, 'Mié'), (3, 'Jue'), (4, 'Vie')) AS v(n, label);
$$;

-- Ausentismo por semana (Sem 1..5) del mes que empieza en p_first. Semanas que no han llegado = null.
CREATE OR REPLACE FUNCTION report_monthly_absenteeism(p_first DATE)
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    WITH bounds AS (
        SELECT p_first AS first_day,
               (p_first + INTERVAL '1 month')::date - 1 AS last_day,
               p_first - (EXTRACT(ISODOW FROM p_first)::int - 1) AS first_monday
    ),
    weeks AS (
        SELECT k + 1 AS n,
               GREATEST(b.first_monday + 7 * k, b.first_day) AS w_from,
               LEAST(b.first_monday + 7 * k + 6, b.last_day) AS w_to
        FROM bounds b, generate_series(0, (b.last_day - b.first_monday) / 7) AS k
    )
    SELECT jsonb_agg(jsonb_build_object(
               'day', 'Sem ' || w.n,
               'absence_percent', CASE WHEN w.w_from > local_today() THEN NULL
                                       ELSE report_absence_percent_or_null(w.w_from, LEAST(w.w_to, local_today())) END
           ) ORDER BY w.n)
    FROM weeks w;
$$;

-- ---------------------------------------------------------------------
-- 2) GET /daycares  -> lista de estancias con cobertura de hoy
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION report_daycares()
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    SELECT jsonb_build_object(
        'total', COUNT(*),
        'items', COALESCE(jsonb_agg(jsonb_build_object(
            'id', c.daycare_id, 'name', c.name, 'address', c.address,
            'present', c.present, 'required', c.required, 'level', c.level
        ) ORDER BY c.name), '[]'::jsonb))
    FROM report_daycare_coverage(local_today(), local_today()) c;
$$;

-- ---------------------------------------------------------------------
-- 1) GET /reports/overview  -> pantalla de Inicio
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION report_overview()
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    WITH cov AS (SELECT * FROM report_daycare_coverage(local_today(), local_today()))
    SELECT jsonb_build_object(
        'total_staff', (SELECT COUNT(*) FROM users u JOIN roles r ON r.role_id = u.role_id
                         WHERE u.is_active AND r.description <> 'director'),
        'present_today', (SELECT COALESCE(SUM(present), 0) FROM cov),
        'hires_month', (SELECT COUNT(*) FROM personnel_history h
                         WHERE h.action = 'Hired'
                           AND h.action_date BETWEEN date_trunc('month', local_today())::date AND local_today()),
        'departures_month', (SELECT COUNT(*) FROM personnel_history h
                              WHERE h.action = 'Terminated'
                                AND h.action_date BETWEEN date_trunc('month', local_today())::date AND local_today()),
        'total_daycares', (SELECT COUNT(*) FROM cov),
        'alert_count', (SELECT COUNT(*) FROM cov WHERE level <> 'complete'),
        'worst_coverage', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                       'id', w.daycare_id, 'name', w.name, 'address', w.address,
                       'present', w.present, 'required', w.required, 'level', w.level
                   ) ORDER BY w.ratio, w.name), '[]'::jsonb)
            FROM (SELECT cov.*,
                         CASE WHEN required = 0 THEN 1 ELSE present::numeric / required END AS ratio
                  FROM cov
                  WHERE level <> 'complete'
                  ORDER BY ratio, name
                  LIMIT 5) w),
        'weekly_absenteeism', report_weekly_absenteeism()
    );
$$;

-- ---------------------------------------------------------------------
-- 5) GET /reports/statistics?period=today|week|month&ref=YYYY-MM-DD
--    today = hoy; week = lunes a domingo de la semana de ref; month = mes de ref.
--    El rango nunca pasa de hoy. Totales en personas-dia + promedio por dia con turnos.
--    chart: Lun-Vie de la semana (today/week) o Sem 1..5 del mes (month).
-- ---------------------------------------------------------------------
DROP FUNCTION IF EXISTS report_statistics(TEXT);
CREATE OR REPLACE FUNCTION report_statistics(p_period TEXT, p_ref DATE DEFAULT NULL)
RETURNS JSONB
LANGUAGE plpgsql STABLE AS $$
DECLARE
    v_today DATE := local_today();
    v_ref DATE := LEAST(COALESCE(p_ref, local_today()), local_today());
    v_from DATE;
    v_to DATE;
    v_chart JSONB;
BEGIN
    CASE p_period
        WHEN 'today' THEN
            v_from := v_today;
            v_to := v_today;
            v_chart := report_weekly_absenteeism(v_today);
        WHEN 'week' THEN
            v_from := v_ref - (EXTRACT(ISODOW FROM v_ref)::int - 1);
            v_to := LEAST(v_from + 6, v_today);
            v_chart := report_weekly_absenteeism(v_from);
        WHEN 'month' THEN
            v_from := date_trunc('month', v_ref)::date;
            v_to := LEAST((v_from + INTERVAL '1 month')::date - 1, v_today);
            v_chart := report_monthly_absenteeism(v_from);
        ELSE
            RAISE EXCEPTION 'Periodo inválido';
    END CASE;

    RETURN (
        WITH pd AS (SELECT * FROM report_person_days(v_from, v_to)),
        totals AS (
            SELECT COUNT(*) FILTER (WHERE status IN ('on_time', 'minor_delay', 'major_delay')) AS present,
                   COUNT(*) AS expected,
                   COUNT(DISTINCT work_date) AS days
            FROM pd
        ),
        cov AS (
            SELECT c.*, CASE WHEN c.required = 0 THEN 1 ELSE c.present::numeric / c.required END AS ratio
            FROM report_daycare_coverage(v_from, v_to) c
        )
        SELECT jsonb_build_object(
            'period', p_period, 'from', v_from, 'to', v_to,
            'days',         t.days,
            'avg_present',  CASE WHEN t.days > 0 THEN ROUND(t.present::numeric / t.days)::int ELSE 0 END,
            'avg_expected', CASE WHEN t.days > 0 THEN ROUND(t.expected::numeric / t.days)::int ELSE 0 END,
            'coverage_percent', CASE WHEN t.expected > 0 THEN ROUND(100.0 * t.present / t.expected)::int ELSE 0 END,
            'present',     t.present,
            'expected',    t.expected,
            'on_time',     (SELECT COUNT(*) FROM pd WHERE status = 'on_time'),
            'minor_delay', (SELECT COUNT(*) FROM pd WHERE status = 'minor_delay'),
            'major_delay', (SELECT COUNT(*) FROM pd WHERE status = 'major_delay'),
            'absent',      (SELECT COUNT(*) FROM pd WHERE status = 'absent'),
            'pending',     (SELECT COUNT(*) FROM pd WHERE status = 'pending'),
            'ranking', (
                SELECT COALESCE(jsonb_agg(jsonb_build_object(
                           'id', r.daycare_id, 'name', r.name, 'address', r.address,
                           'present', r.present, 'required', r.required, 'level', r.level,
                           'percent', LEAST(100, ROUND(r.ratio * 100))::int
                       ) ORDER BY r.ratio DESC, r.name), '[]'::jsonb)
                FROM (SELECT * FROM cov ORDER BY ratio DESC, name LIMIT 10) r),
            'alerts', (
                SELECT COALESCE(jsonb_agg(jsonb_build_object(
                           'id', a.daycare_id, 'daycare', a.name,
                           'level', a.level, 'message', 'Personal insuficiente'
                       ) ORDER BY a.ratio, a.name), '[]'::jsonb)
                FROM (SELECT * FROM cov WHERE level <> 'complete' ORDER BY ratio, name LIMIT 10) a),
            'chart', v_chart
        )
        FROM totals t
    );
END;
$$;

-- ---------------------------------------------------------------------
-- 3) GET /daycares/{id}/summary  -> detalle de estancia
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION report_daycare_summary(p_daycare_id UUID)
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    WITH cov AS (SELECT * FROM report_daycare_coverage(local_today(), local_today(), p_daycare_id)),
    today_pd AS (SELECT * FROM report_person_days(local_today(), local_today(), p_daycare_id)),
    mo AS (SELECT date_trunc('month', local_today())::date AS first_day)
    SELECT jsonb_build_object(
        'id', d.daycare_id,
        'name', d.name,
        'address', d.address,
        'manager', (SELECT u.name || ' ' || u.lastname
                      FROM users u JOIN roles r ON r.role_id = u.role_id
                     WHERE u.daycare_id = d.daycare_id AND r.description = 'encargado' AND u.is_active
                     ORDER BY u.email LIMIT 1),
        'present', (SELECT present FROM cov),
        'required', (SELECT required FROM cov),
        'level', (SELECT level FROM cov),
        'areas', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                       'area', x.name, 'present', x.present, 'required', x.required,
                       'level', coverage_level(x.present, x.required)
                   ) ORDER BY x.name), '[]'::jsonb)
            FROM (SELECT a.name,
                         (SELECT COUNT(*) FROM today_pd t
                           WHERE t.area_id = a.area_id
                             AND t.status IN ('on_time', 'minor_delay', 'major_delay'))::int AS present,
                         CASE WHEN EXISTS (SELECT 1 FROM today_pd) THEN a.minimum_active_staff ELSE 0 END AS required
                  FROM area a WHERE a.daycare_id = d.daycare_id) x),
        'month', to_char(local_today(), 'YYYY-MM'),
        'hires_month', (SELECT COUNT(*) FROM personnel_history h JOIN users u ON u.user_id = h.user_id
                         WHERE u.daycare_id = d.daycare_id AND h.action = 'Hired'
                           AND h.action_date BETWEEN (SELECT first_day FROM mo) AND local_today()),
        'departures_month', (SELECT COUNT(*) FROM personnel_history h JOIN users u ON u.user_id = h.user_id
                              WHERE u.daycare_id = d.daycare_id AND h.action = 'Terminated'
                                AND h.action_date BETWEEN (SELECT first_day FROM mo) AND local_today()),
        'absenteeism_percent', report_absence_percent((SELECT first_day FROM mo), local_today(), d.daycare_id),
        'people', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                       'id', t.user_id,
                       'name', u.name || ' ' || u.lastname,
                       'area', a.name,
                       'clock_in', to_char(t.check_in AT TIME ZONE 'America/Monterrey', 'HH24:MI'),
                       'status', t.status
                   ) ORDER BY u.name, u.lastname), '[]'::jsonb)
            FROM today_pd t
            JOIN users u ON u.user_id = t.user_id
            JOIN area a ON a.area_id = t.area_id)
    )
    FROM daycare d
    WHERE d.daycare_id = p_daycare_id;
$$;

-- ---------------------------------------------------------------------
-- 4) GET /users/{id}/summary?month=YYYY-MM  -> detalle de persona
--    p_month = primer dia del mes (NULL = mes actual)
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION report_user_summary(p_user_id UUID, p_month DATE DEFAULT NULL)
RETURNS JSONB
LANGUAGE sql STABLE AS $$
    WITH m AS (
        SELECT date_trunc('month', COALESCE(p_month, local_today()))::date AS first_day
    ),
    rng AS (
        SELECT m.first_day,
               LEAST((m.first_day + INTERVAL '1 month')::date - 1, local_today()) AS last_day
        FROM m
    ),
    pd AS (SELECT p.* FROM rng, report_person_days(rng.first_day, rng.last_day, NULL, p_user_id) p),
    today_pd AS (SELECT * FROM report_person_days(local_today(), local_today(), NULL, p_user_id))
    SELECT jsonb_build_object(
        'id', u.user_id,
        'name', u.name || ' ' || u.lastname,
        'position', po.description,
        'daycare', dc.name,
        'area', (SELECT a.name FROM shift s JOIN area a ON a.area_id = s.area_id
                  WHERE s.user_id = u.user_id AND s.is_active
                  ORDER BY s.valid_from DESC NULLS LAST LIMIT 1),
        'today', (SELECT jsonb_build_object(
                         'status', t.status,
                         'clock_in', to_char(t.check_in AT TIME ZONE 'America/Monterrey', 'HH24:MI'),
                         'clock_out', to_char(t.check_out AT TIME ZONE 'America/Monterrey', 'HH24:MI'))
                    FROM today_pd t LIMIT 1),
        'month', to_char((SELECT first_day FROM rng), 'YYYY-MM'),
        'on_time', (SELECT COUNT(*) FROM pd WHERE status = 'on_time'),
        'late', (SELECT COUNT(*) FROM pd WHERE status IN ('minor_delay', 'major_delay')),
        'absent', (SELECT COUNT(*) FROM pd WHERE status = 'absent'),
        'records', (
            SELECT COALESCE(jsonb_agg(jsonb_build_object(
                       'date', p.work_date,
                       'clock_in', to_char(p.check_in AT TIME ZONE 'America/Monterrey', 'HH24:MI'),
                       'clock_out', to_char(p.check_out AT TIME ZONE 'America/Monterrey', 'HH24:MI'),
                       'status', p.status
                   ) ORDER BY p.work_date DESC), '[]'::jsonb)
            FROM pd p WHERE p.status <> 'pending')
    )
    FROM users u
    JOIN daycare dc ON dc.daycare_id = u.daycare_id
    LEFT JOIN positions po ON po.position_id = u.position_id
    WHERE u.user_id = p_user_id;
$$;

-- ---------------------------------------------------------------------
-- 6) GET /reports/history?period=today|week|month  -> altas y bajas
--    today = hoy; week = ultimos 7 dias; month = ultimos 31 dias
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION report_history(p_period TEXT)
RETURNS JSONB
LANGUAGE plpgsql STABLE AS $$
DECLARE
    v_to DATE := local_today();
    v_from DATE;
BEGIN
    v_from := CASE p_period
        WHEN 'today' THEN v_to
        WHEN 'week'  THEN v_to - 6
        WHEN 'month' THEN v_to - 30
    END;
    IF v_from IS NULL THEN
        RAISE EXCEPTION 'Periodo inválido';
    END IF;

    RETURN (
        SELECT jsonb_build_object('items', COALESCE(jsonb_agg(jsonb_build_object(
                   'id', h.personnel_history_id,
                   'kind', CASE h.action WHEN 'Hired' THEN 'addition' ELSE 'removal' END,
                   'description', (CASE h.action WHEN 'Hired' THEN 'Alta de ' ELSE 'Baja de ' END)
                                  || u.name || ' ' || u.lastname,
                   'daycare', dc.name,
                   'date', h.action_date,
                   'actor', cb.name || ' ' || cb.lastname,
                   'notes', h.notes
               ) ORDER BY h.action_date DESC, h.personnel_history_id), '[]'::jsonb))
        FROM personnel_history h
        JOIN users u ON u.user_id = h.user_id
        JOIN daycare dc ON dc.daycare_id = u.daycare_id
        JOIN users cb ON cb.user_id = h.changed_by
        WHERE h.action IN ('Hired', 'Terminated')
          AND h.action_date BETWEEN v_from AND v_to
    );
END;
$$;

-- =====================================================================
-- EXPORTACIONES (GET /reports/export)
-- Devuelven filas planas ya calculadas; Python solo arma el PDF o el Excel.
-- p_daycare_id NULL = todas las estancias.
-- =====================================================================

-- Asistencias: una fila por persona-dia con turno (sin las "pending").
CREATE OR REPLACE FUNCTION report_export_attendance(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (work_date DATE, daycare TEXT, person TEXT, area TEXT, entry_hour TEXT,
               check_in TEXT, check_out TEXT, status TEXT, raw_status TEXT, minutes_late INT, notes TEXT)
LANGUAGE sql STABLE AS $$
    SELECT pd.work_date, dc.name, u.name || ' ' || u.lastname, a.name,
           to_char(pd.entry_hour, 'FMHH24:MI'),
           to_char(pd.check_in AT TIME ZONE 'America/Monterrey', 'FMHH24:MI'),
           to_char(pd.check_out AT TIME ZONE 'America/Monterrey', 'FMHH24:MI'),
           pd.status, pd.raw_status, pd.minutes_late, pd.notes
    FROM report_person_days(p_from, p_to, p_daycare_id) pd
    JOIN users u ON u.user_id = pd.user_id
    JOIN area a ON a.area_id = pd.area_id
    JOIN daycare dc ON dc.daycare_id = pd.daycare_id
    WHERE pd.status <> 'pending'
    ORDER BY pd.work_date, dc.name, u.name, u.lastname;
$$;

-- Faltas, retardos y salidas anticipadas (subconjunto de las asistencias).
CREATE OR REPLACE FUNCTION report_export_incidents(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (work_date DATE, daycare TEXT, person TEXT, area TEXT, entry_hour TEXT,
               check_in TEXT, check_out TEXT, status TEXT, raw_status TEXT, minutes_late INT, notes TEXT)
LANGUAGE sql STABLE AS $$
    SELECT x.*
    FROM report_export_attendance(p_from, p_to, p_daycare_id) x
    WHERE x.status IN ('minor_delay', 'major_delay', 'absent') OR x.raw_status = 'Left Early'
    ORDER BY x.work_date, x.daycare, x.person;
$$;

-- Rotacion por estancia: personal activo, altas, bajas, % de rotacion y % de ausentismo del periodo.
CREATE OR REPLACE FUNCTION report_export_turnover(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (daycare TEXT, active_staff INT, hires INT, departures INT,
               turnover_percent NUMERIC, absence_percent NUMERIC)
LANGUAGE sql STABLE AS $$
    SELECT dc.name,
           st.active::int,
           COALESCE(h.hires, 0)::int,
           COALESCE(h.departures, 0)::int,
           CASE WHEN st.active > 0 THEN ROUND(100.0 * COALESCE(h.departures, 0) / st.active, 1) ELSE 0 END,
           report_absence_percent(p_from, p_to, dc.daycare_id)
    FROM daycare dc
    LEFT JOIN LATERAL (
        SELECT COUNT(*) AS active
        FROM users u JOIN roles r ON r.role_id = u.role_id
        WHERE u.daycare_id = dc.daycare_id AND u.is_active AND r.description <> 'director'
    ) st ON TRUE
    LEFT JOIN LATERAL (
        SELECT COUNT(*) FILTER (WHERE ph.action = 'Hired') AS hires,
               COUNT(*) FILTER (WHERE ph.action = 'Terminated') AS departures
        FROM personnel_history ph JOIN users u ON u.user_id = ph.user_id
        WHERE u.daycare_id = dc.daycare_id AND ph.action_date BETWEEN p_from AND p_to
    ) h ON TRUE
    WHERE p_daycare_id IS NULL OR dc.daycare_id = p_daycare_id
    ORDER BY dc.name;
$$;

-- Movimientos de personal: todas las acciones del historial en el periodo.
CREATE OR REPLACE FUNCTION report_export_movements(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (action_date DATE, kind TEXT, person TEXT, daycare TEXT, actor TEXT, notes TEXT)
LANGUAGE sql STABLE AS $$
    SELECT h.action_date,
           CASE h.action WHEN 'Hired' THEN 'Alta' WHEN 'Terminated' THEN 'Baja' ELSE h.action END,
           u.name || ' ' || u.lastname,
           dc.name,
           cb.name || ' ' || cb.lastname,
           h.notes
    FROM personnel_history h
    JOIN users u ON u.user_id = h.user_id
    JOIN daycare dc ON dc.daycare_id = u.daycare_id
    JOIN users cb ON cb.user_id = h.changed_by
    WHERE h.action_date BETWEEN p_from AND p_to
      AND (p_daycare_id IS NULL OR u.daycare_id = p_daycare_id)
    ORDER BY h.action_date, dc.name, u.name;
$$;

-- Cobertura por estancia y dia (solo dias con turnos programados).
CREATE OR REPLACE FUNCTION report_export_coverage(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (work_date DATE, daycare TEXT, present INT, required INT, level TEXT)
LANGUAGE sql STABLE AS $$
    SELECT days.d, c.name, c.present, c.required, c.level
    FROM (SELECT p_from + n AS d FROM generate_series(0, p_to - p_from) AS n) days
    CROSS JOIN LATERAL report_daycare_coverage(days.d, days.d, p_daycare_id) c
    WHERE c.expected > 0
    ORDER BY days.d, c.name;
$$;
