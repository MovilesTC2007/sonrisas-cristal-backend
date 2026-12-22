-- Checks authenticate(): correct results, and bcrypt also runs for unknown and inactive accounts.
-- Everything is rolled back.
BEGIN;

INSERT INTO daycare (name, address) VALUES ('Login test', 'Login test');
INSERT INTO roles (description) VALUES ('Login test');
INSERT INTO positions (description) VALUES ('Login test');

INSERT INTO users (daycare_id, name, lastname, password_hash, email, role_id, position_id, is_active)
SELECT d.daycare_id, 'Login', 'Test',
       crypt(encode(hmac('right-password', get_password_pepper(), 'sha256'), 'base64'), gen_salt('bf', 12)),
       t.email, r.role_id, p.position_id, t.is_active
FROM (VALUES ('timing-active@example.test', TRUE), ('timing-inactive@example.test', FALSE)) AS t(email, is_active)
JOIN daycare d ON d.name = 'Login test'
JOIN roles r ON r.description = 'Login test'
JOIN positions p ON p.description = 'Login test';

-- Fastest of 5 calls, in milliseconds (the minimum is the least affected by noise)
CREATE FUNCTION pg_temp.fastest_ms(p_email TEXT) RETURNS NUMERIC LANGUAGE plpgsql AS $$
DECLARE
    v_start TIMESTAMPTZ;
    v_ms NUMERIC;
    v_best NUMERIC;
BEGIN
    FOR i IN 1..5 LOOP
        v_start := clock_timestamp();
        PERFORM authenticate(p_email, 'wrong-password');
        v_ms := extract(epoch FROM clock_timestamp() - v_start) * 1000;
        v_best := least(v_best, v_ms);
    END LOOP;
    RETURN v_best;
END;
$$;

DO $$
DECLARE
    v_known NUMERIC := pg_temp.fastest_ms('timing-active@example.test');
    v_unknown NUMERIC := pg_temp.fastest_ms('timing-unknown@example.test');
    v_inactive NUMERIC := pg_temp.fastest_ms('timing-inactive@example.test');
BEGIN
    RAISE NOTICE 'fastest call: known % ms, unknown % ms, inactive % ms', round(v_known, 1), round(v_unknown, 1), round(v_inactive, 1);
    ASSERT authenticate('TIMING-active@example.test', 'right-password') IS NOT NULL, 'valid login failed';
    ASSERT authenticate('timing-active@example.test', 'wrong-password') IS NULL, 'wrong password accepted';
    ASSERT authenticate('timing-inactive@example.test', 'right-password') IS NULL, 'inactive user accepted';
    ASSERT authenticate('timing-unknown@example.test', 'right-password') IS NULL, 'unknown user accepted';
    ASSERT v_unknown > v_known / 2, 'unknown email answers faster than a known one';
    ASSERT v_inactive > v_known / 2, 'inactive account answers faster than an active one';
END;
$$;

ROLLBACK;
