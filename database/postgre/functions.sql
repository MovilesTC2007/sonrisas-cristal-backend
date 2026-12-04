CREATE EXTENSION IF NOT EXISTS pgcrypto;

-- Fecha de hoy en la zona del negocio (el servidor corre en UTC).
CREATE OR REPLACE FUNCTION local_today()
RETURNS DATE
LANGUAGE sql STABLE AS $$
    SELECT (now() AT TIME ZONE 'America/Monterrey')::date;
$$;

-- AUTHORIZATION RESOURCES (facts the policy needs)

DROP FUNCTION IF EXISTS get_user_resource(UUID);
CREATE FUNCTION get_user_resource(p_user_id UUID)
RETURNS TABLE (user_id UUID, role TEXT, daycare_id UUID)
LANGUAGE sql AS $$
    SELECT u.user_id, r.description, u.daycare_id
    FROM users u
    JOIN roles r ON r.role_id = u.role_id
    WHERE u.user_id = p_user_id AND u.is_active = TRUE;
$$;

-- Logout blacklist.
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

CREATE OR REPLACE FUNCTION get_roles()
RETURNS TABLE (role_id UUID, description TEXT)
LANGUAGE sql AS $$
    SELECT r.role_id, r.description
    FROM roles r
    ORDER BY r.description;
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

-- get daycare data by its ID
DROP FUNCTION IF EXISTS get_daycare_by_id(UUID);
CREATE FUNCTION get_daycare_by_id(p_daycare_id UUID)
RETURNS TABLE (daycare_id UUID, name TEXT, address TEXT, low_delay INT, medium_delay INT, absence INT,
               latitude NUMERIC, longitude NUMERIC, geofence_radius_meters INT)
LANGUAGE sql AS $$
    SELECT d.daycare_id, d.name, d.address, d.low_delay, d.medium_delay, d.absence,
           d.latitude, d.longitude, d.geofence_radius_meters
    FROM daycare d WHERE d.daycare_id = p_daycare_id;
$$;

-- list every daycare with its geolocation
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

-- Minimal catalog used by encargados to choose a transfer destination
CREATE OR REPLACE FUNCTION get_transfer_daycares()
RETURNS TABLE (daycare_id UUID, name TEXT)
LANGUAGE sql AS $$
    SELECT d.daycare_id, d.name
    FROM daycare d
    ORDER BY d.name;
$$;

-- create a daycare
DROP FUNCTION IF EXISTS add_daycare(TEXT, TEXT, INT, INT, INT);
DROP FUNCTION IF EXISTS add_daycare(TEXT, TEXT, INT, INT, INT, NUMERIC, NUMERIC, INT);
-- Coordenadas como DOUBLE PRECISION: psycopg manda los float de Python asi y Postgres no los
-- convierte solo a NUMERIC al elegir la funcion. La columna las guarda como NUMERIC.
CREATE FUNCTION add_daycare(p_name TEXT, p_address TEXT, p_low_delay INT, p_medium_delay INT, p_absence INT,
                            p_latitude DOUBLE PRECISION DEFAULT NULL, p_longitude DOUBLE PRECISION DEFAULT NULL,
                            p_geofence_radius_meters INT DEFAULT 150)
RETURNS UUID
LANGUAGE sql AS $$
    INSERT INTO daycare (name, address, low_delay, medium_delay, absence, latitude, longitude, geofence_radius_meters)
    VALUES (p_name, p_address, p_low_delay, p_medium_delay, p_absence, p_latitude, p_longitude, COALESCE(p_geofence_radius_meters, 150))
    RETURNING daycare_id;
$$;

-- modify a daycare
DROP FUNCTION IF EXISTS modify_daycare(UUID, TEXT, TEXT, INT, INT, INT);
DROP FUNCTION IF EXISTS modify_daycare(UUID, TEXT, TEXT, INT, INT, INT, NUMERIC, NUMERIC, INT);
CREATE FUNCTION modify_daycare(p_daycare_id UUID, p_name TEXT, p_address TEXT, p_low_delay INT, p_medium_delay INT, p_absence INT,
                               p_latitude DOUBLE PRECISION DEFAULT NULL, p_longitude DOUBLE PRECISION DEFAULT NULL,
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

-- get an area info by its ID (daycare id, name and minimum active staff)
CREATE OR REPLACE FUNCTION get_area_by_id(p_area_id UUID)
RETURNS TABLE (daycare_id UUID, name TEXT, minimum_active_staff INT)
LANGUAGE sql AS $$
    SELECT a.daycare_id, a.name, a.minimum_active_staff FROM area a WHERE a.area_id = p_area_id;
$$;

-- get the areas of a daycare by its ID
CREATE OR REPLACE FUNCTION get_daycare_areas(p_daycare_id UUID)
RETURNS TABLE (area_id UUID, name TEXT, minimum_active_staff INT)
LANGUAGE sql AS $$
    SELECT a.area_id, a.name, a.minimum_active_staff FROM area a WHERE a.daycare_id = p_daycare_id;
$$;

-- get the ID of the users in a specific area
CREATE OR REPLACE FUNCTION get_area_personnel(p_area_id UUID)
RETURNS TABLE (user_id UUID)
LANGUAGE sql AS $$
    SELECT DISTINCT s.user_id FROM shift s WHERE s.area_id = p_area_id;
$$;

-- create an area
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

-- create a new invitation code
DROP FUNCTION IF EXISTS generate_invitation_code(UUID, UUID, UUID, TEXT, TEXT, BOOLEAN, TIMESTAMP);
CREATE OR REPLACE FUNCTION generate_invitation_code(
    p_daycare_id UUID, p_role_id UUID, p_position_id UUID,
    p_name TEXT, p_lastname TEXT, p_expires_at TIMESTAMP, p_created_by UUID
)
RETURNS TEXT
LANGUAGE plpgsql AS $$
DECLARE
    v_alphabet CONSTANT TEXT := 'ABCDEFGHJKLMNPQRSTUVWXYZ0123456789';
    v_code TEXT;
    v_bytes BYTEA;
BEGIN
    FOR i IN 1..5 LOOP
        v_bytes := gen_random_bytes(6);
        v_code := '';
        FOR j IN 0..5 LOOP
            v_code := v_code || substr(v_alphabet, 1 + (get_byte(v_bytes, j) % length(v_alphabet)), 1);
        END LOOP;

        INSERT INTO invitation_code (daycare_id, role_id, position_id, name, lastname, is_active, expires_at, code, created_by)
        VALUES (p_daycare_id, p_role_id, p_position_id, p_name, p_lastname, TRUE, p_expires_at, v_code, p_created_by)
        ON CONFLICT (code) DO NOTHING;

        IF FOUND THEN
            RETURN v_code;
        END IF;
    END LOOP;

    RAISE EXCEPTION 'Could not generate a unique code';
END;
$$;

-- USERS

-- get an user info by its ID (daycare, name, lastmame, email, role, position, is_active, last_update_date)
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

-- Move active staff, their current/future shifts, and the audit record atomically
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
        RAISE EXCEPTION 'La estancia actual del personal cambió, vuelve a intentarlo';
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
        GREATEST(COALESCE(s.valid_from, local_today()), local_today()),
        s.valid_until, s.is_active, s.request_id
    FROM shift s
    JOIN area a ON a.area_id = s.area_id
    WHERE s.user_id = p_user_id
      AND a.daycare_id = p_source_daycare_id
      AND s.is_active = TRUE
      AND (s.valid_until IS NULL OR s.valid_until >= local_today());

    UPDATE shift s
    SET valid_until = CASE
            WHEN s.valid_from IS NULL OR s.valid_from < local_today() THEN local_today() - 1
            ELSE s.valid_until
        END,
        is_active = FALSE,
        updated_at = now()
    FROM area a
    WHERE s.area_id = a.area_id
      AND s.user_id = p_user_id
      AND a.daycare_id = p_source_daycare_id
      AND s.is_active = TRUE
      AND (s.valid_until IS NULL OR s.valid_until >= local_today());

    UPDATE users
    SET daycare_id = p_destination_daycare_id, updated_at = now()
    WHERE users.user_id = p_user_id;

    INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
    VALUES (
        p_user_id,
        'Transferred',
        local_today(),
        format('Traslado de %s a %s (área %s)', v_source_name, v_destination_name,
               (SELECT a.name FROM area a WHERE a.area_id = p_destination_area_id)),
        p_changed_by
    );

    RETURN QUERY SELECT p_user_id, p_destination_daycare_id;
END;
$$;


-- REQUESTS

-- get the requests by id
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
    UPDATE shift SET user_id = p_user_id, area_id = p_area_id, entry_hour = p_entry_hour, exit_hour = p_exit_hour, workday = p_workday, valid_from = p_valid_from,
        valid_until = CASE WHEN is_active AND NOT p_is_active AND p_valid_until IS NULL THEN local_today() - 1 ELSE p_valid_until END,
        is_active = p_is_active, request_id = p_request_id, updated_at = now()
    WHERE shift_id = p_shift_id
    RETURNING shift_id;
$$;

-- get a shift data by its id
CREATE OR REPLACE FUNCTION get_shift_data_by_id(p_shift_id UUID)
RETURNS TABLE (user_id UUID, area_id UUID, entry_hour TIME, exit_hour TIME, workday SMALLINT, valid_from DATE, valid_until DATE, is_active BOOLEAN, request_id UUID)
LANGUAGE sql AS $$
    SELECT s.user_id, s.area_id, s.entry_hour, s.exit_hour, s.workday, s.valid_from, s.valid_until, s.is_active, s.request_id FROM shift s WHERE s.shift_id = p_shift_id;
$$;

-- get an users current shift days, returns the ids of their shift
DROP FUNCTION IF EXISTS get_user_current_shift_days(UUID);
CREATE OR REPLACE FUNCTION get_user_current_shift_days(p_user_id UUID)
RETURNS TABLE (shift_id UUID, workday SMALLINT, entry_hour TIME, exit_hour TIME, area_name TEXT)
LANGUAGE sql STABLE AS $$
    SELECT s.shift_id, s.workday, s.entry_hour, s.exit_hour, a.name
    FROM shift s
    JOIN area a ON a.area_id = s.area_id
    WHERE s.user_id = p_user_id AND s.is_active
      AND (s.valid_from IS NULL OR s.valid_from <= local_today())
      AND (s.valid_until IS NULL OR s.valid_until >= local_today())
    ORDER BY s.workday, s.entry_hour;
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

-- Turno de una persona para un dia. Incluye turnos ya cerrados (traslados, bajas) que
-- cubrian ese dia, para poder sincronizar registros hechos sin internet.
CREATE OR REPLACE FUNCTION shift_for_day(p_user_id UUID, p_date DATE)
RETURNS UUID
LANGUAGE sql STABLE AS $$
    SELECT s.shift_id
    FROM shift s
    WHERE s.user_id = p_user_id
      AND (s.is_active OR s.valid_until IS NOT NULL)
      AND s.workday = EXTRACT(DOW FROM p_date)::smallint
      AND (s.valid_from IS NULL OR s.valid_from <= p_date)
      AND (s.valid_until IS NULL OR s.valid_until >= p_date)
    ORDER BY s.is_active DESC, s.entry_hour
    LIMIT 1;
$$;

-- Estado segun los minutos de retraso y los umbrales de la estancia (RF-06):
-- < low_delay a tiempo, < absence retardo, desde absence falta.
CREATE OR REPLACE FUNCTION classify_arrival(p_shift_id UUID, p_date DATE, p_check_in TIMESTAMPTZ)
RETURNS status_of_attendance
LANGUAGE sql STABLE AS $$
    SELECT CASE
        WHEN p_check_in IS NULL THEN NULL
        WHEN late.minutes < d.low_delay THEN 'Attended'::status_of_attendance
        WHEN late.minutes < d.absence THEN 'Late'::status_of_attendance
        ELSE 'Absent'::status_of_attendance
    END
    FROM shift s
    JOIN area a ON a.area_id = s.area_id
    JOIN daycare d ON d.daycare_id = a.daycare_id
    CROSS JOIN LATERAL (
        SELECT EXTRACT(EPOCH FROM (p_check_in - ((p_date + s.entry_hour) AT TIME ZONE 'America/Monterrey'))) / 60 AS minutes
    ) late
    WHERE s.shift_id = p_shift_id;
$$;

-- Registra una entrada.
--   * Sin p_check_in usa la hora del servidor (NTP, RF-03); con hora (registro hecho sin
--     internet) la valida: no futura, del mismo dia y de los ultimos 31 dias.
--   * Sin p_shift_id elige el turno de ese dia; con turno verifica que sea de la persona y del dia.
--   * El estado lo calcula el servidor. Solo la responsable (p_trusted) puede fijarlo, por
--     ejemplo para registrar una falta.
DROP FUNCTION IF EXISTS add_attendance(UUID, UUID, DATE, TIMESTAMPTZ, status_of_attendance, TEXT, UUID, TEXT);
CREATE OR REPLACE FUNCTION add_attendance(
    p_user_id UUID, p_shift_id UUID, p_attendance_date DATE, p_check_in TIMESTAMPTZ,
    p_status status_of_attendance, p_notes TEXT, p_registered_by UUID, p_uuid TEXT,
    p_trusted BOOLEAN DEFAULT FALSE, p_location_review BOOLEAN DEFAULT FALSE
)
RETURNS UUID
LANGUAGE plpgsql AS $$
DECLARE
    v_check_in TIMESTAMPTZ;
    v_date DATE;
    v_shift_id UUID;
    v_status status_of_attendance;
    v_attendance_id UUID;
BEGIN
    IF p_trusted AND p_status = 'Absent' THEN
        v_check_in := NULL;
    ELSE
        v_check_in := COALESCE(p_check_in, now());
        IF v_check_in > now() + INTERVAL '5 minutes' THEN
            RAISE EXCEPTION 'La hora de entrada no puede estar en el futuro';
        END IF;
    END IF;

    v_date := COALESCE(p_attendance_date, (COALESCE(v_check_in, now()) AT TIME ZONE 'America/Monterrey')::date);
    IF v_check_in IS NOT NULL AND (v_check_in AT TIME ZONE 'America/Monterrey')::date <> v_date THEN
        RAISE EXCEPTION 'La hora de entrada no corresponde a la fecha del registro';
    END IF;
    IF v_date > local_today() OR v_date < local_today() - 31 THEN
        RAISE EXCEPTION 'Solo se pueden registrar asistencias de hoy o de los últimos 31 días';
    END IF;

    IF p_shift_id IS NULL THEN
        v_shift_id := shift_for_day(p_user_id, v_date);
        IF v_shift_id IS NULL THEN
            RAISE EXCEPTION 'No hay un turno asignado para ese día';
        END IF;
    ELSE
        SELECT s.shift_id INTO v_shift_id
        FROM shift s
        WHERE s.shift_id = p_shift_id AND s.user_id = p_user_id
          AND (s.is_active OR s.valid_until IS NOT NULL)
          AND s.workday = EXTRACT(DOW FROM v_date)::smallint
          AND (s.valid_from IS NULL OR s.valid_from <= v_date)
          AND (s.valid_until IS NULL OR s.valid_until >= v_date);
        IF NOT FOUND THEN
            RAISE EXCEPTION 'El turno no corresponde a esa persona o a ese día';
        END IF;
    END IF;

    v_status := CASE
        WHEN p_trusted AND p_status IS NOT NULL THEN p_status
        ELSE classify_arrival(v_shift_id, v_date, v_check_in)
    END;

    INSERT INTO attendance (user_id, shift_id, attendance_date, check_in, status, notes, registered_by, uuid, location_review)
    VALUES (p_user_id, v_shift_id, v_date, v_check_in, v_status, p_notes, p_registered_by, p_uuid, p_location_review)
    RETURNING attendance_id INTO v_attendance_id;
    RETURN v_attendance_id;
END;
$$;

-- Registra la salida en la entrada abierta de ese dia. Si sale antes de su hora (menos la
-- tolerancia) y habia llegado a tiempo, queda como "Left Early".
CREATE OR REPLACE FUNCTION register_checkout(p_user_id UUID, p_date DATE, p_check_out TIMESTAMPTZ)
RETURNS UUID
LANGUAGE plpgsql AS $$
DECLARE
    v_check_out TIMESTAMPTZ := COALESCE(p_check_out, now());
    v_date DATE;
    v_attendance attendance%ROWTYPE;
    v_exit_at TIMESTAMPTZ;
    v_low_delay INT;
BEGIN
    IF v_check_out > now() + INTERVAL '5 minutes' THEN
        RAISE EXCEPTION 'La hora de salida no puede estar en el futuro';
    END IF;
    v_date := COALESCE(p_date, (v_check_out AT TIME ZONE 'America/Monterrey')::date);

    SELECT a.* INTO v_attendance
    FROM attendance a
    WHERE a.user_id = p_user_id AND a.attendance_date = v_date
      AND a.check_in IS NOT NULL AND a.check_out IS NULL
    ORDER BY a.check_in DESC
    LIMIT 1
    FOR UPDATE;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'No hay una entrada abierta para registrar la salida';
    END IF;
    IF v_check_out <= v_attendance.check_in THEN
        RAISE EXCEPTION 'La salida debe ser posterior a la entrada';
    END IF;

    SELECT (v_date + s.exit_hour) AT TIME ZONE 'America/Monterrey', d.low_delay
    INTO v_exit_at, v_low_delay
    FROM shift s
    JOIN area a ON a.area_id = s.area_id
    JOIN daycare d ON d.daycare_id = a.daycare_id
    WHERE s.shift_id = v_attendance.shift_id;

    UPDATE attendance
    SET check_out = v_check_out,
        status = CASE
            WHEN status = 'Attended' AND v_check_out < v_exit_at - make_interval(mins => v_low_delay) THEN 'Left Early'::status_of_attendance
            ELSE status
        END
    WHERE attendance_id = v_attendance.attendance_id;
    RETURN v_attendance.attendance_id;
END;
$$;

-- Corrige una asistencia. Sin estado explicito se recalcula con la nueva hora de entrada.
CREATE OR REPLACE FUNCTION modify_attendance(p_attendance_id UUID, p_check_in TIMESTAMPTZ, p_check_out TIMESTAMPTZ, p_status status_of_attendance, p_notes TEXT)
RETURNS UUID
LANGUAGE sql AS $$
    UPDATE attendance a
    SET check_in = p_check_in,
        check_out = p_check_out,
        status = COALESCE(
            p_status,
            CASE WHEN p_check_in IS NULL THEN 'Absent'::status_of_attendance
                 ELSE classify_arrival(a.shift_id, a.attendance_date, p_check_in) END
        ),
        notes = p_notes
    WHERE a.attendance_id = p_attendance_id
    RETURNING a.attendance_id;
$$;

-- Falta, retardo o incidencia registrada por la responsable para el dia de hoy.
-- Falta y retardo crean o corrigen la asistencia (asi cuentan en las estadisticas);
-- una incidencia de salud o conducta queda en el historial de la persona.
CREATE OR REPLACE FUNCTION register_incidence(
    p_user_id UUID, p_type TEXT, p_arrival TIME, p_category TEXT, p_notes TEXT, p_registered_by UUID
)
RETURNS UUID
LANGUAGE plpgsql AS $$
DECLARE
    v_date DATE := local_today();
    v_shift_id UUID;
    v_check_in TIMESTAMPTZ;
    v_status status_of_attendance;
    v_existing attendance%ROWTYPE;
    v_id UUID;
BEGIN
    IF p_type = 'incident' THEN
        INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
        VALUES (p_user_id, 'Incidencia', v_date, concat_ws(': ', p_category, p_notes), p_registered_by)
        RETURNING personnel_history_id INTO v_id;
        RETURN v_id;
    END IF;

    v_shift_id := shift_for_day(p_user_id, v_date);
    IF v_shift_id IS NULL THEN
        RAISE EXCEPTION 'Esta persona no tiene turno hoy';
    END IF;

    SELECT a.* INTO v_existing
    FROM attendance a
    WHERE a.shift_id = v_shift_id AND a.attendance_date = v_date
    FOR UPDATE;

    IF p_type = 'absence' THEN
        v_check_in := CASE WHEN FOUND THEN v_existing.check_in END;
        v_status := 'Absent';
    ELSIF p_type = 'delay' THEN
        IF p_arrival IS NULL THEN
            RAISE EXCEPTION 'Indica la hora de llegada';
        END IF;
        v_check_in := (v_date + p_arrival) AT TIME ZONE 'America/Monterrey';
        IF v_check_in > now() + INTERVAL '5 minutes' THEN
            RAISE EXCEPTION 'La hora de llegada no puede estar en el futuro';
        END IF;
        v_status := classify_arrival(v_shift_id, v_date, v_check_in);
    ELSE
        RAISE EXCEPTION 'Tipo de incidencia inválido';
    END IF;

    IF v_existing.attendance_id IS NOT NULL THEN
        UPDATE attendance SET check_in = v_check_in, status = v_status, notes = p_notes
        WHERE attendance_id = v_existing.attendance_id;
        INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
        VALUES (p_user_id, 'Corrección de asistencia', v_date,
                CASE p_type WHEN 'absence' THEN 'Registrada como falta' ELSE 'Registrado retardo' END
                    || COALESCE('. ' || p_notes, ''),
                p_registered_by);
        RETURN v_existing.attendance_id;
    END IF;

    INSERT INTO attendance (user_id, shift_id, attendance_date, check_in, status, notes, registered_by, uuid)
    VALUES (p_user_id, v_shift_id, v_date, v_check_in, v_status, p_notes, p_registered_by, gen_random_uuid()::text)
    RETURNING attendance_id INTO v_id;
    RETURN v_id;
END;
$$;

-- Baja en un solo paso (RF-11, RF-23): desactiva la cuenta, cierra sus turnos el ultimo dia
-- (los reportes conservan lo trabajado hasta entonces) y registra el motivo.
CREATE OR REPLACE FUNCTION deactivate_user(p_user_id UUID, p_last_day DATE, p_reason TEXT, p_changed_by UUID)
RETURNS UUID
LANGUAGE plpgsql AS $$
BEGIN
    IF p_last_day > local_today() THEN
        RAISE EXCEPTION 'El último día no puede estar en el futuro';
    END IF;

    UPDATE users SET is_active = FALSE, updated_at = now()
    WHERE user_id = p_user_id AND is_active;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'La persona ya está dada de baja';
    END IF;

    UPDATE shift
    SET valid_until = p_last_day, is_active = FALSE, updated_at = now()
    WHERE user_id = p_user_id AND is_active
      AND (valid_until IS NULL OR valid_until > p_last_day);

    INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
    VALUES (p_user_id, 'Terminated', p_last_day, p_reason, p_changed_by);

    RETURN p_user_id;
END;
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


-- ATTENDANCE

DROP FUNCTION IF EXISTS get_user_attendance_details(UUID, DATE, DATE);
CREATE OR REPLACE FUNCTION get_user_attendance_details(p_user_id UUID, p_from DATE, p_to DATE)
RETURNS TABLE (attendance_id UUID, attendance_date DATE, check_in TIMESTAMPTZ, check_out TIMESTAMPTZ, status status_of_attendance, notes TEXT, registered_by UUID, registered_by_name TEXT, location_review BOOLEAN)
LANGUAGE sql AS $$
    SELECT a.attendance_id, a.attendance_date, a.check_in, a.check_out, a.status, a.notes,
           a.registered_by, r.name || ' ' || r.lastname, a.location_review
    FROM attendance a
    JOIN users r ON r.user_id = a.registered_by
    WHERE a.user_id = p_user_id AND a.attendance_date BETWEEN p_from AND p_to
    ORDER BY a.attendance_date DESC;
$$;

-- every attendance record of daycare
DROP FUNCTION IF EXISTS get_daycare_attendance_details(UUID, DATE);
CREATE OR REPLACE FUNCTION get_daycare_attendance_details(p_daycare_id UUID, p_date DATE)
RETURNS TABLE (attendance_id UUID, user_id UUID, name TEXT, lastname TEXT, area_name TEXT, check_in TIMESTAMPTZ, check_out TIMESTAMPTZ, status status_of_attendance, registered_by UUID, registered_by_name TEXT, location_review BOOLEAN)
LANGUAGE sql AS $$
    SELECT a.attendance_id, u.user_id, u.name, u.lastname, ar.name,
           a.check_in, a.check_out, a.status, a.registered_by, r.name || ' ' || r.lastname, a.location_review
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

-- get personnel history data by its id (action, date, notes and person who changed)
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


-- REPORTES DE DIRECCION
-- Estados de persona: on_time, minor_delay, major_delay, absent, pending

-- Nivel de cobertura: critical si hay menos del 70%
CREATE OR REPLACE FUNCTION coverage_level(p_present INT, p_required INT)
RETURNS TEXT
LANGUAGE sql IMMUTABLE AS $$
    SELECT CASE
        WHEN p_required <= 0 OR p_present >= p_required THEN 'complete'
        WHEN p_present::numeric / p_required < 0.7 THEN 'critical'
        ELSE 'partial'
    END;
$$;

-- Una fila por persona con turno en cada dia, con su estado (absent, pending, minor_delay, major_delay, on_time)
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
                             >= dc.medium_delay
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
    -- Un turno desactivado sigue contando dentro de su vigencia (traslados, cambios de turno).
    JOIN shift s ON s.workday = EXTRACT(DOW FROM days.d)::smallint
                AND (s.is_active OR s.valid_until IS NOT NULL)
                AND (s.valid_from IS NULL OR s.valid_from <= days.d)
                AND (s.valid_until IS NULL OR s.valid_until >= days.d)
    JOIN users u ON u.user_id = s.user_id
    -- Quien ya fue dado de baja cuenta hasta su ultimo dia.
    LEFT JOIN (
        SELECT ph.user_id, max(ph.action_date) AS last_day
        FROM personnel_history ph
        WHERE ph.action = 'Terminated'
        GROUP BY ph.user_id
    ) term ON term.user_id = u.user_id
    JOIN area ar ON ar.area_id = s.area_id
    JOIN daycare dc ON dc.daycare_id = ar.daycare_id
    LEFT JOIN attendance att ON att.shift_id = s.shift_id AND att.attendance_date = days.d
    WHERE (u.is_active OR days.d <= term.last_day)
      AND (p_daycare_id IS NULL OR ar.daycare_id = p_daycare_id)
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

-- Ausentismo de lunes a viernes de la semana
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

-- Ausentismo por semana del mes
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

-- lista de estancias con cobertura de hoy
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

-- pantalla de Inicio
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

-- estadíticas semanales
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

-- summary/detalle de estancia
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

-- summary/detalle de persona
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

-- Historial de personal para Direccion (altas, bajas, traslados, correcciones, incidencias)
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
                   'kind', CASE h.action
                       WHEN 'Hired' THEN 'addition'
                       WHEN 'Terminated' THEN 'removal'
                       WHEN 'Transferred' THEN 'transfer'
                       WHEN 'Corrección de asistencia' THEN 'correction'
                       WHEN 'Incidencia' THEN 'incident'
                       ELSE 'update'
                   END,
                   'description', CASE h.action
                       WHEN 'Hired' THEN 'Alta de '
                       WHEN 'Terminated' THEN 'Baja de '
                       WHEN 'Transferred' THEN 'Traslado de '
                       WHEN 'Corrección de asistencia' THEN 'Corrección de asistencia de '
                       WHEN 'Incidencia' THEN 'Incidencia de '
                       ELSE h.action || ': '
                   END || u.name || ' ' || u.lastname,
                   'daycare', dc.name,
                   'date', h.action_date,
                   'actor', cb.name || ' ' || cb.lastname,
                   'notes', h.notes
               ) ORDER BY h.action_date DESC, h.personnel_history_id), '[]'::jsonb))
        FROM personnel_history h
        JOIN users u ON u.user_id = h.user_id
        JOIN daycare dc ON dc.daycare_id = u.daycare_id
        JOIN users cb ON cb.user_id = h.changed_by
        WHERE h.action_date BETWEEN v_from AND v_to
    );
END;
$$;

-- EXPORTACIONES (GET /reports/export)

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

-- Faltas, retardos y salidas anticipadas
CREATE OR REPLACE FUNCTION report_export_incidents(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (work_date DATE, daycare TEXT, person TEXT, area TEXT, entry_hour TEXT,
               check_in TEXT, check_out TEXT, status TEXT, raw_status TEXT, minutes_late INT, notes TEXT)
LANGUAGE sql STABLE AS $$
    SELECT x.*
    FROM report_export_attendance(p_from, p_to, p_daycare_id) x
    WHERE x.status IN ('minor_delay', 'major_delay', 'absent') OR x.raw_status = 'Left Early'
    ORDER BY x.work_date, x.daycare, x.person;
$$;

-- Rotacion por estancia (users activos, altas, bajas, %rotación y %ausentismo)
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

-- Movimientos de personal
CREATE OR REPLACE FUNCTION report_export_movements(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (action_date DATE, kind TEXT, person TEXT, daycare TEXT, actor TEXT, notes TEXT)
LANGUAGE sql STABLE AS $$
    SELECT h.action_date,
           CASE h.action WHEN 'Hired' THEN 'Alta' WHEN 'Terminated' THEN 'Baja' WHEN 'Transferred' THEN 'Traslado' ELSE h.action END,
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

-- Cobertura por estancia y dia
CREATE OR REPLACE FUNCTION report_export_coverage(p_from DATE, p_to DATE, p_daycare_id UUID DEFAULT NULL)
RETURNS TABLE (work_date DATE, daycare TEXT, present INT, required INT, level TEXT)
LANGUAGE sql STABLE AS $$
    SELECT days.d, c.name, c.present, c.required, c.level
    FROM (SELECT p_from + n AS d FROM generate_series(0, p_to - p_from) AS n) days
    CROSS JOIN LATERAL report_daycare_coverage(days.d, days.d, p_daycare_id) c
    WHERE c.expected > 0
    ORDER BY days.d, c.name;
$$;
