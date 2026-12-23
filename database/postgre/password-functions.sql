-- Read the pepper from its mounted secret
CREATE OR REPLACE FUNCTION get_password_pepper()
RETURNS TEXT
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog
AS $$
    SELECT rtrim(pg_read_file('/run/secrets/password_pepper'), E'\r\n');
$$;

REVOKE ALL ON FUNCTION get_password_pepper() FROM PUBLIC;

-- Redeem an invitation and create its user
-- La cuenta nace activa (sin eso no podria iniciar sesion), guarda la aceptacion del
-- aviso de privacidad y deja el alta en el historial para los reportes de rotacion.
CREATE OR REPLACE FUNCTION redeem_invitation_code(p_code TEXT, p_email TEXT, p_password TEXT)
RETURNS UUID
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
DECLARE
    v_invitation invitation_code%ROWTYPE;
    v_user_id UUID;
BEGIN
    DELETE FROM invitation_code ic
    WHERE ic.code = upper(p_code) AND ic.expires_at > now()
    RETURNING ic.* INTO v_invitation;
    IF NOT FOUND THEN
        RETURN NULL;
    END IF;

    INSERT INTO users (daycare_id, name, lastname, password_hash, email, role_id, position_id, is_active, privacy_accepted_at)
    VALUES (
        v_invitation.daycare_id, v_invitation.name, v_invitation.lastname,
        crypt(encode(hmac(p_password, get_password_pepper(), 'sha256'), 'base64'), gen_salt('bf', 12)),
        p_email, v_invitation.role_id, v_invitation.position_id, TRUE, now()
    )
    RETURNING user_id INTO v_user_id;

    INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
    VALUES (v_user_id, 'Hired', local_today(), 'Alta con código de invitación', COALESCE(v_invitation.created_by, v_user_id));

    RETURN v_user_id;
END;
$$;

-- Authenticate an active user by email and password
-- The comparison stays in the select list on purpose: in a WHERE it rejects NULL rows,
-- so the planner turns the LEFT JOIN into an inner join and unknown emails skip bcrypt.
-- That made them answer much faster and revealed which accounts exist.
CREATE OR REPLACE FUNCTION authenticate(p_email TEXT, p_password TEXT)
RETURNS UUID
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    SELECT CASE
        WHEN crypt(
            encode(hmac(p_password, get_password_pepper(), 'sha256'), 'base64'),
            COALESCE(u.password_hash, gen_salt('bf', 12))
        ) = u.password_hash THEN u.user_id
    END
    FROM (SELECT 1) AS probe
    LEFT JOIN users u ON lower(u.email) = lower(p_email) AND u.is_active = TRUE;
$$;

-- Create a user
CREATE OR REPLACE FUNCTION add_user(
    p_daycare_id UUID, p_name TEXT, p_lastname TEXT, p_password TEXT,
    p_email TEXT, p_role_id UUID, p_position_id UUID, p_is_active BOOLEAN
)
RETURNS UUID
LANGUAGE sql
SECURITY DEFINER
SET search_path = pg_catalog, public
AS $$
    INSERT INTO users (daycare_id, name, lastname, password_hash, email, role_id, position_id, is_active)
    VALUES (
        p_daycare_id, p_name, p_lastname,
        crypt(encode(hmac(p_password, get_password_pepper(), 'sha256'), 'base64'), gen_salt('bf', 12)),
        p_email, p_role_id, p_position_id, p_is_active
    )
    RETURNING user_id;
$$;
