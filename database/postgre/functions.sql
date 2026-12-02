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
