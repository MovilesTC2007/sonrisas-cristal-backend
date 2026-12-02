-- POSTGRESQL
-- Seed data for local/dev use. Run this AFTER tables.sql, against the same fresh database.
-- Lookups use natural keys (names/emails) instead of hardcoded ids, since IDENTITY ids
-- depend on insertion order and shouldn't be assumed.

BEGIN;

-- ---------------------------------------------------------------------------
-- roles / positions
-- ---------------------------------------------------------------------------
INSERT INTO roles (description) VALUES
    ('director'),
    ('encargado'),
    ('staff');

INSERT INTO positions (description) VALUES
    ('director'),
    ('encargado'),
    ('profesor'),
    ('limpieza'),
    ('asistente');

-- ---------------------------------------------------------------------------
-- daycare / area
-- ---------------------------------------------------------------------------
INSERT INTO daycare (name, address, tolerance_minutes) VALUES
    ('Sonrisas Cristal - Apodaca', 'Av. Apodaca 123, Apodaca', 10),
    ('Sonrisas Cristal - Norte', 'Calle Pino 45, Monterrey', 5);

INSERT INTO area (daycare_id, name, minimum_active_staff)
SELECT daycare_id, 'Lactantes', 2 FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'
UNION ALL
SELECT daycare_id, 'Maternal', 2 FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'
UNION ALL
SELECT daycare_id, 'Preescolar', 1 FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'
UNION ALL
SELECT daycare_id, 'Lactantes', 1 FROM daycare WHERE name = 'Sonrisas Cristal - Norte'
UNION ALL
SELECT daycare_id, 'Maternal', 1 FROM daycare WHERE name = 'Sonrisas Cristal - Norte';

-- ---------------------------------------------------------------------------
-- invitation codes
-- ---------------------------------------------------------------------------
-- name/lastname/position_id/is_active are the predefined fields the invitee
-- inherits on redemption (see redeem_invitation_code); the invitee only ever
-- supplies their own email/password.
INSERT INTO invitation_code (daycare_id, code, role_id, position_id, name, lastname, is_active, expires_at)
SELECT d.daycare_id, 'ABC123', r.role_id, p.position_id, 'Lucía', 'Torres', TRUE, now() + INTERVAL '30 days'
FROM daycare d, roles r, positions p
WHERE d.name = 'Sonrisas Cristal - Apodaca' AND r.description = 'staff' AND p.description = 'profesor'
UNION ALL
SELECT d.daycare_id, 'NORTE1', r.role_id, p.position_id, 'Valeria', 'Cruz', TRUE, now() + INTERVAL '30 days'
FROM daycare d, roles r, positions p
WHERE d.name = 'Sonrisas Cristal - Norte' AND r.description = 'staff' AND p.description = 'asistente';

-- ---------------------------------------------------------------------------
-- users
-- NOTE: password_hash values below are placeholder strings, NOT real bcrypt
-- hashes of any actual password. Replace with real hashes if you need to log
-- in through the app using this seed.
-- ---------------------------------------------------------------------------
-- Seed users through add_user() so hashes are properly peppered + salted.
-- All seed users share the dev password 'Test1234!'. Development only.
-- Requires: schema -> functions.sql -> password-functions.sql -> this file.

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'),
    'Laura', 'Gómez', 'Test1234!', 'laura.gomez@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'director'),
    (SELECT position_id FROM positions WHERE description = 'director'),
    TRUE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'),
    'Marta', 'Pérez', 'Test1234!', 'marta.perez@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'staff'),
    (SELECT position_id FROM positions WHERE description = 'profesor'),
    TRUE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'),
    'Diego', 'Hernández', 'Test1234!', 'diego.hernandez@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'encargado'),
    (SELECT position_id FROM positions WHERE description = 'encargado'),
    TRUE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'),
    'Sofía', 'Ramírez', 'Test1234!', 'sofia.ramirez@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'staff'),
    (SELECT position_id FROM positions WHERE description = 'asistente'),
    TRUE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Apodaca'),
    'Carlos', 'Ibarra', 'Test1234!', 'carlos.ibarra@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'staff'),
    (SELECT position_id FROM positions WHERE description = 'asistente'),
    FALSE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Norte'),
    'Patricia', 'Luna', 'Test1234!', 'patricia.luna@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'director'),
    (SELECT position_id FROM positions WHERE description = 'director'),
    TRUE);

SELECT add_user(
    (SELECT daycare_id FROM daycare WHERE name = 'Sonrisas Cristal - Norte'),
    'Jorge', 'Salinas', 'Test1234!', 'jorge.salinas@sonrisascristal.com',
    (SELECT role_id FROM roles WHERE description = 'staff'),
    (SELECT position_id FROM positions WHERE description = 'profesor'),
    TRUE);
    
-- ---------------------------------------------------------------------------
-- shift (Mon-Fri, workday 1..5, open-ended — valid_until NULL means "current")
-- ---------------------------------------------------------------------------
INSERT INTO shift (area_id, user_id, entry_hour, exit_hour, workday, valid_from, valid_until, is_active)
SELECT a.area_id, u.user_id, '08:00'::time, '16:00'::time, wd.workday, CURRENT_DATE - 30, NULL::date, TRUE
FROM users u
JOIN area a ON a.name = 'Lactantes' AND a.daycare_id = u.daycare_id
CROSS JOIN generate_series(1, 5) AS wd(workday)
WHERE u.email = 'marta.perez@sonrisascristal.com'
UNION ALL
SELECT a.area_id, u.user_id, '08:00'::time, '16:00'::time, wd.workday, CURRENT_DATE - 30, NULL::date, TRUE
FROM users u
JOIN area a ON a.name = 'Maternal' AND a.daycare_id = u.daycare_id
CROSS JOIN generate_series(1, 5) AS wd(workday)
WHERE u.email = 'diego.hernandez@sonrisascristal.com'
UNION ALL
SELECT a.area_id, u.user_id, '09:00'::time, '17:00'::time, wd.workday, CURRENT_DATE - 30, NULL::date, TRUE
FROM users u
JOIN area a ON a.name = 'Preescolar' AND a.daycare_id = u.daycare_id
CROSS JOIN generate_series(1, 5) AS wd(workday)
WHERE u.email = 'sofia.ramirez@sonrisascristal.com'
UNION ALL
SELECT a.area_id, u.user_id, '07:30'::time, '15:30'::time, wd.workday, CURRENT_DATE - 30, NULL::date, TRUE
FROM users u
JOIN area a ON a.name = 'Lactantes' AND a.daycare_id = u.daycare_id
CROSS JOIN generate_series(1, 5) AS wd(workday)
WHERE u.email = 'jorge.salinas@sonrisascristal.com';

-- ---------------------------------------------------------------------------
-- attendance
-- shift_id is resolved by matching the user's shift whose workday equals the
-- day-of-week of attendance_date (Postgres EXTRACT(DOW ...) uses the same
-- 0=Sun..6=Sat convention as the workday column).
-- uuid is now required (NOT NULL UNIQUE); generated per row.
-- ---------------------------------------------------------------------------
INSERT INTO attendance (user_id, shift_id, attendance_date, check_in, check_out, status, notes, registered_by, uuid)
SELECT u.user_id, s.shift_id, d.attendance_date, d.check_in, d.check_out, d.status, d.notes, u.user_id, gen_random_uuid()::text
FROM users u
JOIN LATERAL (
    VALUES
        (DATE '2026-11-02', TIMESTAMPTZ '2026-11-02 07:58:00-06', TIMESTAMPTZ '2026-11-02 16:05:00-06', 'Attended'::status_of_attendance, NULL),
        (DATE '2026-11-03', TIMESTAMPTZ '2026-11-03 08:15:00-06', TIMESTAMPTZ '2026-11-03 16:00:00-06', 'Late'::status_of_attendance, 'Tráfico'),
        (DATE '2026-11-04', TIMESTAMPTZ '2026-11-04 07:55:00-06', TIMESTAMPTZ '2026-11-04 16:02:00-06', 'Attended'::status_of_attendance, NULL),
        (DATE '2026-11-05', NULL, NULL, 'Absent'::status_of_attendance, 'Enfermedad, justificada'),
        (DATE '2026-11-06', TIMESTAMPTZ '2026-11-06 07:57:00-06', TIMESTAMPTZ '2026-11-06 16:01:00-06', 'Attended'::status_of_attendance, NULL)
) AS d(attendance_date, check_in, check_out, status, notes) ON TRUE
JOIN shift s ON s.user_id = u.user_id AND s.workday = EXTRACT(DOW FROM d.attendance_date)::smallint
WHERE u.email = 'marta.perez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, s.shift_id, d.attendance_date, d.check_in, d.check_out, d.status, d.notes, u.user_id, gen_random_uuid()::text
FROM users u
JOIN LATERAL (
    VALUES
        (DATE '2026-11-02', TIMESTAMPTZ '2026-11-02 08:00:00-06', TIMESTAMPTZ '2026-11-02 16:00:00-06', 'Attended'::status_of_attendance, NULL),
        (DATE '2026-11-03', TIMESTAMPTZ '2026-11-03 08:05:00-06', TIMESTAMPTZ '2026-11-03 15:50:00-06', 'Left Early'::status_of_attendance, 'Salida anticipada')
) AS d(attendance_date, check_in, check_out, status, notes) ON TRUE
JOIN shift s ON s.user_id = u.user_id AND s.workday = EXTRACT(DOW FROM d.attendance_date)::smallint
WHERE u.email = 'diego.hernandez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, s.shift_id, d.attendance_date, d.check_in, d.check_out, d.status, d.notes, u.user_id, gen_random_uuid()::text
FROM users u
JOIN LATERAL (
    VALUES
        (DATE '2026-11-02', TIMESTAMPTZ '2026-11-02 07:28:00-06', TIMESTAMPTZ '2026-11-02 15:31:00-06', 'Attended'::status_of_attendance, NULL),
        (DATE '2026-11-03', TIMESTAMPTZ '2026-11-03 07:29:00-06', TIMESTAMPTZ '2026-11-03 15:35:00-06', 'Attended'::status_of_attendance, NULL)
) AS d(attendance_date, check_in, check_out, status, notes) ON TRUE
JOIN shift s ON s.user_id = u.user_id AND s.workday = EXTRACT(DOW FROM d.attendance_date)::smallint
WHERE u.email = 'jorge.salinas@sonrisascristal.com';

-- ---------------------------------------------------------------------------
-- requests
-- ---------------------------------------------------------------------------
INSERT INTO requests (user_id, type, status, request_date, resolved_at, resolved_by, notes)
SELECT u.user_id, 'Sick Leave'::types_of_requests, 'Approved'::status_of_requests,
       now() - INTERVAL '5 days', now() - INTERVAL '4 days', admin.user_id, 'Permiso médico'
FROM users u, users admin
WHERE u.email = 'marta.perez@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Personal Leave'::types_of_requests, 'Pending'::status_of_requests,
       now() - INTERVAL '1 day', NULL, NULL, 'Solicita cambiar a turno de Preescolar'
FROM users u
WHERE u.email = 'diego.hernandez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Vacation'::types_of_requests, 'Rejected'::status_of_requests,
       now() - INTERVAL '10 days', now() - INTERVAL '9 days', admin.user_id, 'Periodo saturado, se reagenda para el siguiente trimestre'
FROM users u, users admin
WHERE u.email = 'sofia.ramirez@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com';

-- ---------------------------------------------------------------------------
-- personnel_history (previous_value / new_value ya no existen; se pasan a notes)
-- ---------------------------------------------------------------------------
INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
SELECT u.user_id, 'Hired', CURRENT_DATE - 30, 'Alta inicial. Puesto: profesor', admin.user_id
FROM users u, users admin
WHERE u.email = 'marta.perez@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Hired', CURRENT_DATE - 30, 'Alta inicial. Puesto: profesor', admin.user_id
FROM users u, users admin
WHERE u.email = 'diego.hernandez@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Hired', CURRENT_DATE - 30, 'Alta inicial. Puesto: asistente', admin.user_id
FROM users u, users admin
WHERE u.email = 'sofia.ramirez@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Hired', CURRENT_DATE - 60, 'Alta inicial. Puesto: asistente', admin.user_id
FROM users u, users admin
WHERE u.email = 'carlos.ibarra@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Terminated', CURRENT_DATE - 2, 'Renuncia voluntaria (activo -> inactivo)', admin.user_id
FROM users u, users admin
WHERE u.email = 'carlos.ibarra@sonrisascristal.com' AND admin.email = 'laura.gomez@sonrisascristal.com'
UNION ALL
SELECT u.user_id, 'Hired', CURRENT_DATE - 20, 'Alta inicial. Puesto: profesor', admin.user_id
FROM users u, users admin
WHERE u.email = 'jorge.salinas@sonrisascristal.com' AND admin.email = 'patricia.luna@sonrisascristal.com';

COMMIT;



-- =====================================================================
-- DATOS DUMMY (simulacion) - Directorio nacional de estancias
-- Agregado al seed base. Se corre solo al crear el contenedor de la BD,
-- despues del seed base de arriba y antes de 04-api-role.sql.
--
-- 115 estancias (directorio nacional) x 12 empleados c/u = 1,380 usuarios.
-- Por estancia: 1 encargada (role=encargado) + 11 staff en 4 areas
-- (Lactantes, Maternal, Preescolar, Apoyo); 1 staff inactivo (baja).
-- Turnos Lun-Vie para cada empleado activo en su area.
-- Reportes por estancia (para revisar por el administrador/encargado):
--   * 1 solicitud (requests) en estado Pending creada por un empleado.
--   * 1 registro de historial (personnel_history) tipo reporte de rotacion,
--     con la encargada como changed_by.
-- Password de todos los usuarios dummy: 'Test1234!' (solo desarrollo).
-- Usa las funciones del backend: add_daycare, add_area, add_user, add_shift.
-- =====================================================================

BEGIN;

-- roles / positions (idempotente: ya existen por el seed base de arriba)
INSERT INTO roles (description) VALUES ('director'),('encargado'),('staff')
    ON CONFLICT (description) DO NOTHING;
INSERT INTO positions (description) VALUES
    ('director'),('encargado'),('profesor'),('limpieza'),('asistente')
    ON CONFLICT (description) DO NOTHING;

-- -------------------------------------------------------------------
-- Estancias (daycare)
-- -------------------------------------------------------------------
CREATE TEMP TABLE tmp_dc(pin INT PRIMARY KEY, name TEXT, address TEXT) ON COMMIT DROP;
INSERT INTO tmp_dc (pin, name, address) VALUES
    (1, 'Estancia Infantil Gotitas de amor', 'Estado de México (dirección no registrada)'),
    (2, 'Estancia infantil La Florida', 'Guanajuato (dirección no registrada)'),
    (3, 'Centro de Atención Infantil Chiquitines', 'Querétaro (dirección no registrada)'),
    (4, 'ATENCIÓN PEDAGÓGICA PARA LA NIÑEZ AC DIEGO RIVERA', 'Alfonso Sierra Manzana 004, Ejidos de San Agustin, 56344 Cd. Nezahualcóyotl, Méx.'),
    (5, 'Estancia Infantil Frida Kahlo', 'Pedro Ascencio 6, Calixtlahuaca, 50280 Calixtlahuaca, Méx. (el mapa muestra además CP 50200)'),
    (6, 'Centro de Atención Infantil FANTASIA', 'Leopoldo Auer 105-B, Vallejo Poniente, Gustavo A. Madero, 07790 CDMX'),
    (7, 'Centro de Atención Infantil Elpidia Gutiérrez', 'Cruz del Farol 39, Miguel Hidalgo 4ta Secc, Tlalpan, 14248 CDMX'),
    (8, 'Estancia Infantil Matilda II', 'Triton 46, Ensueños, 54740 Cuautitlán Izcalli, Méx.'),
    (9, 'Estancia Infantil Los Ángeles', 'Galeana 9, San Francisco Tlaltenco, Tláhuac, 13400 CDMX'),
    (10, 'Centro de Atención infantil Magic Center', 'Enrique Enríquez 20, Constitución de 1917, Iztapalapa, 09260 CDMX'),
    (11, 'ESTANCIA INFANTIL BLANQUITA', 'Manzana 42, Lote 23, Av. Miguel Hidalgo, Consejo Agrarista Mexicano, Iztapalapa, 09760 CDMX'),
    (12, 'Centro de Atención Infantil Yoltzin', 'Playa Icacos 59, Reforma Iztaccihuatl Nte., Iztacalco, 08810 CDMX'),
    (13, 'Estancia Infantil Matilda', 'Coyotepec Manzana 031, Cumbria, 54740 Cuautitlán Izcalli, Méx.'),
    (14, 'Estancia Infantil Cedi Ollin', 'San Martín Caballero 76, Ejido de San Francisco Tepojaco, 54745 Cuautitlán Izcalli, Méx.'),
    (15, 'Jardin de niños y guarderia mi pequeño mundo', 'Coatl 70, Cd Amanecer, 55267 Ecatepec de Morelos, Méx.'),
    (16, 'Estancia Infantil Amanecer', 'San Luis Potosí (dirección no registrada)'),
    (17, 'Estancia Infantil Mi Pequeño Hogar 1', 'San Luis Potosí (dirección no registrada)'),
    (18, 'Estancia infantil Mis Amores', 'San Luis Potosí (dirección no registrada)'),
    (19, 'Alebrijes Pedro Linares Preescolar y Guardería', 'San Luis Potosí (dirección no registrada)'),
    (20, 'Estancia Infantil Perlita', 'San Luis Potosí (dirección no registrada)'),
    (21, 'Centro de Atención Infantil El Mundo de Los Minimis', 'San Luis Potosí (dirección no registrada)'),
    (22, 'Estancia Infantil Sueños Y Colores', 'Veracruz (dirección no registrada)'),
    (23, 'Centro de Atención Infantil Plaza Sesamo', 'San Luis Potosí (dirección no registrada)'),
    (24, 'Colegio Infantil La Princesa Caramelo', 'Zacatecas (dirección no registrada)'),
    (25, 'Estancia Infantil Canta y Cuenta', 'Jalisco (dirección no registrada)'),
    (26, 'EL RINCON DE LOS NIÑOS', 'Colima (dirección no registrada)'),
    (27, 'CAI PASITOS', 'San Luis Potosí (dirección no registrada)'),
    (28, 'Centro de Atención Infantil Alebrijes Pedro Linares(Estancia infantil y Preescolar)', 'San Luis Potosí (dirección no registrada)'),
    (29, 'Estancia Infantil Mi Pequeño Hogar 2', 'San Luis Potosí (dirección no registrada)'),
    (30, 'Centro de Atención infantil Jugando a Aprender', 'Michoacán (dirección no registrada)'),
    (31, 'Pequeñitos Mi escuelita', 'Herradura Tahiti 1956, Fracc. Magallanes, Lomas de Magallanes, 39680 Acapulco de Juárez, Gro.'),
    (32, 'Estancia Infantil "Garabatos"', 'Av. Gral. Maximiliano Gamez 3160, Ruiz Cortines, 80190 Culiacán Rosales, Sin.'),
    (33, 'Estancia Infantil Carita Feliz', 'Chihuahua (dirección no registrada)'),
    (34, 'Guardería y Estancia Infantil Mundo Mágico', 'Matamoros 406, Zona Centro, 89600 Altamira, Tamps.'),
    (35, 'Centro Educativo Martin Luther King', 'C. Rio Danubio 1481, Magdalenas, 27010 Torreón, Coah.'),
    (36, 'Estancia Infantil YUNI', 'Chihuahua (dirección no registrada)'),
    (37, 'Estancia Infantil Mi Tia Meche', 'Chihuahua (dirección no registrada)'),
    (38, 'ESTANCIA INFANTIL MI ANGELITO AZUL', 'José Silva Sánchez 558, Américo Villarreal Guerra, 87004 Cd. Victoria, Tamps.'),
    (39, 'Estancia Infantil Juego, me divierto y aprendo', 'Chiapas (dirección no registrada)'),
    (40, 'Estancia Infantil Getsemani', 'Tabasco (dirección no registrada)'),
    (41, 'Estancia Infantil y Kinder Magic World', 'Guerrero (dirección no registrada)'),
    (42, 'Estancia Infantil El Mundo De Sofía', 'Chiapas (dirección no registrada)'),
    (43, 'Guardería y preescolar Pequeñitos', 'Guerrero (dirección no registrada)'),
    (44, 'Estancia Infantil Mundo Feliz', 'Veracruz (dirección no registrada)'),
    (45, 'Estancia Infantil Paso a Pasito', 'Guerrero (dirección no registrada)'),
    (46, 'Centro Educativo y Centro de Atención Infantil El Mundo de Sofía', 'Chiapas (dirección no registrada)'),
    (47, 'Estancia infantil y kinder Magic World', 'Guerrero (dirección no registrada)'),
    (48, 'ESTANCIA INFANTIL MI CASITA', 'Baja California (dirección no registrada)'),
    (49, 'ESTANCIA INFANTIL ARCO IRIS', 'Baja California (dirección no registrada)'),
    (50, 'ESTANCIA INFANTIL SUPER KIDS', 'Baja California (dirección no registrada)'),
    (51, 'ESTANCIA INFANTIL ANGELITOS TRAVIESOS', 'Baja California (dirección no registrada)'),
    (52, 'ESTANCIA INFANTIL PEQUEÑOS EXPLORADORES', 'Baja California (dirección no registrada)'),
    (53, 'ESTANCIA INFANTIL MIS PRECIOSOS MOMENTOS 2', 'Baja California (dirección no registrada)'),
    (54, 'ESTANCIA INFANTIL INTEGRA', 'Baja California (dirección no registrada)'),
    (55, 'ESTANCIA INFANTIL DE ANDY', 'Baja California (dirección no registrada)'),
    (56, 'ESTANCIA INFANTIL MIS PRECIOSOS MOMENTOS 1', 'Baja California (dirección no registrada)'),
    (57, 'ESTANCIA INFANTIL KIDZANIA', 'Baja California (dirección no registrada)'),
    (58, 'ESTANCIA INFANTIL MI MUNDO DE CRISTAL', 'Baja California (dirección no registrada)'),
    (59, 'ESTANCIA INFANTIL LA CASITA DE MAFALDA', 'Av. Mariano Arista 1379, Nueva, 21100 Mexicali, B.C.'),
    (60, 'ESTANCIA INFANTIL MALINALLI', 'Morelos (dirección no registrada)'),
    (61, 'ESTANCIA INFANTIL SONRISAS', 'Morelos (dirección no registrada)'),
    (62, 'ESTANCIA INFANTIL SEYDI', 'Morelos (dirección no registrada)'),
    (63, 'ESTANCIA INFANTIL BURBUJAS', 'Morelos (dirección no registrada)'),
    (64, 'ESTANCIA INFANTIL POOH', 'Morelos (dirección no registrada)'),
    (65, 'Centro de Atención Infantil Ikids', 'Nuevo León (dirección no registrada)'),
    (66, 'Centro Educativo Wissdom', 'Nuevo León (dirección no registrada)'),
    (67, 'Estancia Infantil BRILLASOL', 'Nuevo León (dirección no registrada)'),
    (68, 'ESTANCIA INFANTIL GARDEN WAMBA', 'Nuevo León (dirección no registrada)'),
    (69, 'Centro de Desarrollo y Cuidado Anna Freud', 'Nuevo León (dirección no registrada)'),
    (70, 'ESTANCIA INFANTIL MINNIE', 'Nuevo León (dirección no registrada)'),
    (71, 'ESTANCIA INFANTIL Y PREESCOLAR ALDEMALU', 'Nuevo León (dirección no registrada)'),
    (72, 'ESTANCIA INFANTIL LOS AMIGOS DE DANNY', 'Nuevo León (dirección no registrada)'),
    (73, 'ESTANCIA INFANTIL DINO HAPPY KIDS', 'Nuevo León (dirección no registrada)'),
    (74, 'ESTANCIA INFANTIL EL MUNDO DE ZOE', 'Nuevo León (dirección no registrada)'),
    (75, 'INSTITUTO MITRAS', 'Nuevo León (dirección no registrada)'),
    (76, 'INSTITUTO KAIZEN', 'Nuevo León (dirección no registrada)'),
    (77, 'ESTANCIA INFANTIL GOTA', 'Nuevo León (dirección no registrada)'),
    (78, 'ESTANCIA INFANTIL LA CASA AMARILLA', 'Nuevo León (dirección no registrada)'),
    (79, 'ESTANCIA INFANTIL SHALOM', 'Nuevo León (dirección no registrada)'),
    (80, 'GUARDERIA INFANTIL BABY DREAM''S', 'Nuevo León (dirección no registrada)'),
    (81, 'ESTANCIA INFANTIL ARNOLD GESSELL', 'Nuevo León (dirección no registrada)'),
    (82, 'ESTANCIA INFANTIL MI MUNDO PEQUEÑO', 'Nuevo León (dirección no registrada)'),
    (83, 'ESTANCIA INFANTIL BETHEL', 'Nuevo León (dirección no registrada)'),
    (84, 'INSTITUTO ELEANOR ROOSEVELT', 'Nuevo León (dirección no registrada)'),
    (85, 'ESTANCIA INFANTIL ARCOIRIS MAGICO', 'Nuevo León (dirección no registrada)'),
    (86, 'ESTANCIA INFANTIL LOS AMARANTOS', 'Nuevo León (dirección no registrada)'),
    (87, 'ESTANCIA INFANTIL Y PREESCOLAR CLARA CAMPOAMOR', 'Nuevo León (dirección no registrada)'),
    (88, 'COLEGIO BERNARDO ORTIZ DE MONTELLANO', 'Nuevo León (dirección no registrada)'),
    (89, 'INSTITUTO SER Y ESTUDIAR', 'Nuevo León (dirección no registrada)'),
    (90, 'ESTANCIA INFANTIL PRISCILA', 'Nuevo León (dirección no registrada)'),
    (91, 'ESTANCIA INFANTIL MI BODOQUITO', 'Nuevo León (dirección no registrada)'),
    (92, 'ESTANCIA INFANTIL CRECER JUGANDO', 'Nuevo León (dirección no registrada)'),
    (93, 'INSTITUTO SOLES Y ESTRELLAS CAMPUS JUAREZ', 'Nuevo León (dirección no registrada)'),
    (94, 'ESTANCIA INFANTIL CARITA DE ANGEL', 'Nuevo León (dirección no registrada)'),
    (95, 'ESTANCIA INFANTIL CONVIDA', 'Nuevo León (dirección no registrada)'),
    (96, 'ESTANCIA INFANTIL TIEMPO DE NIÑOS', 'Nuevo León (dirección no registrada)'),
    (97, 'COLEGIO ANTONIO CASO', 'Nuevo León (dirección no registrada)'),
    (98, 'JARDIN DE NIÑOS Y GUARDERÍA CARRUSEL', 'Nuevo León (dirección no registrada)'),
    (99, 'ESTANCIA INFANTIL LAS DALIAS', 'Nuevo León (dirección no registrada)'),
    (100, 'ESTANCIA INFANTIL MIMIS', 'Nuevo León (dirección no registrada)'),
    (101, 'ESTANCIA INFANTIL OSITOS', 'Nuevo León (dirección no registrada)'),
    (102, 'ESTANCIA INFANTIL PEKES HOUSE', 'Nuevo León (dirección no registrada)'),
    (103, 'ESTANCIA INFANTIL FOREVER KIDS', 'Nuevo León (dirección no registrada)'),
    (104, 'ESTANCIA INFANTIL GARABATOS', 'Nuevo León (dirección no registrada)'),
    (105, 'ESTANCIA INFANTIL XIMENA', 'Nuevo León (dirección no registrada)'),
    (106, 'ESTANCIA INFANTIL LITTLE EXPLORERS', 'Nuevo León (dirección no registrada)'),
    (107, 'ESTANCIA INFANTIL ARRULLO DE DIOS', 'Nuevo León (dirección no registrada)'),
    (108, 'ESTANCIA INFANTIL ELEONOR ROOSEVELT', 'Nuevo León (dirección no registrada)'),
    (109, 'ESTANCIA INFANTIL ARCOIRIS MAGICO SALINAS', 'Nuevo León (dirección no registrada)'),
    (110, 'ESTANCIA INFANTIL EL PRINCIPITO', 'Nuevo León (dirección no registrada)'),
    (111, 'ESTANCIA INFANTIL MAMI', 'Nuevo León (dirección no registrada)'),
    (112, 'ESTANCIA INFANTIL CREATIVE KIDS', 'Nuevo León (dirección no registrada)'),
    (113, 'CENTRO DE ATENCION INFANTIL PASO A PASITO', 'Nuevo León (dirección no registrada)'),
    (114, 'ESTANCIA INFANTIL PANAMERICAN KIDS', 'Zaragoza 110, Congregación San Pedro, 67328 Santiago, N.L.'),
    (115, 'ESTANCIA INFANTIL PANAMERICAN KIDS LAS HADAS', 'CV39+PQ4, Santiago, N.L. (código Plus)');

-- -------------------------------------------------------------------
-- Empleados (users) + su turno base
-- area vacia / activo=false  => no se le generan turnos
-- -------------------------------------------------------------------
CREATE TEMP TABLE tmp_emp(
    pin INT, seq INT, name TEXT, lastname TEXT, email TEXT,
    role TEXT, position TEXT, area TEXT, is_active BOOLEAN,
    entry TIME, exit TIME
) ON COMMIT DROP;
INSERT INTO tmp_emp (pin, seq, name, lastname, email, role, position, area, is_active, entry, exit) VALUES
    (1, 1, 'Valeria', 'Gómez Rodríguez', 'valeria.gomez.0001@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (1, 2, 'Mónica', 'Ríos Cruz', 'monica.rios.0002@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (1, 3, 'Beatriz', 'García Morales', 'beatriz.garcia.0003@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (1, 4, 'Mariana', 'Díaz Jiménez', 'mariana.diaz.0004@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (1, 5, 'Jimena', 'Ibarra Ruiz', 'jimena.ibarra.0005@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (1, 6, 'Juan', 'Rodríguez Ortiz', 'juan.rodriguez.0006@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (1, 7, 'Karla', 'Castillo Romero', 'karla.castillo.0007@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (1, 8, 'Isabel', 'Ramos Salazar', 'isabel.ramos.0008@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (1, 9, 'Jorge', 'Morales Vega', 'jorge.morales.0009@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (1, 10, 'Verónica', 'Luna Navarro', 'veronica.luna.0010@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (1, 11, 'Raúl', 'Hernández Cervantes', 'raul.hernandez.0011@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (1, 12, 'José', 'Ruiz Figueroa', 'jose.ruiz.0012@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (2, 13, 'Andrea', 'Moreno Gómez', 'andrea.moreno.0013@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (2, 14, 'Guadalupe', 'Figueroa Reyes', 'guadalupe.figueroa.0014@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (2, 15, 'Rosa', 'Gómez Díaz', 'rosa.gomez.0015@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (2, 16, 'Elena', 'Ríos Aguilar', 'elena.rios.0016@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (2, 17, 'Norma', 'García Castillo', 'norma.garcia.0017@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (2, 18, 'Roberto', 'Díaz Guzmán', 'roberto.diaz.0018@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (2, 19, 'Adriana', 'Ibarra Luna', 'adriana.ibarra.0019@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (2, 20, 'Ana', 'Rodríguez Campos', 'ana.rodriguez.0020@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (2, 21, 'Héctor', 'Castillo Salinas', 'hector.castillo.0021@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (2, 22, 'Ximena', 'Ramos Cortés', 'ximena.ramos.0022@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (2, 23, 'Juan', 'Morales Domínguez', 'juan.morales.0023@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (2, 24, 'Arturo', 'Luna Medina', 'arturo.luna.0024@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (3, 25, 'Claudia', 'Navarro Torres', 'claudia.navarro.0025@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (3, 26, 'Silvia', 'Pérez Mendoza', 'silvia.perez.0026@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (3, 27, 'Alejandra', 'Moreno Moreno', 'alejandra.moreno.0027@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (3, 28, 'Regina', 'Figueroa Álvarez', 'regina.figueroa.0028@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (3, 29, 'Sofía', 'Gómez Ríos', 'sofia.gomez.0029@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (3, 30, 'Eduardo', 'Ríos Rojas', 'eduardo.rios.0030@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (3, 31, 'Teresa', 'García Ibarra', 'teresa.garcia.0031@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (3, 32, 'Valeria', 'Díaz Delgado', 'valeria.diaz.0032@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (3, 33, 'Alberto', 'Ibarra Ramos', 'alberto.ibarra.0033@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (3, 34, 'Beatriz', 'Rodríguez Santos', 'beatriz.rodriguez.0034@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (3, 35, 'Roberto', 'Castillo Hernández', 'roberto.castillo.0035@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (3, 36, 'Diego', 'Ramos González', 'diego.ramos.0036@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (4, 37, 'Isabel', 'Medina Ortiz', 'isabel.medina.0037@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (4, 38, 'Patricia', 'Torres Romero', 'patricia.torres.0038@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (4, 39, 'Verónica', 'Navarro Salazar', 'veronica.navarro.0039@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (4, 40, 'Yolanda', 'Pérez Vega', 'yolanda.perez.0040@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (4, 41, 'Gabriela', 'Moreno Navarro', 'gabriela.moreno.0041@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (4, 42, 'Jorge', 'Figueroa Cervantes', 'jorge.figueroa.0042@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (4, 43, 'María', 'Gómez Figueroa', 'maria.gomez.0043@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (4, 44, 'Andrea', 'Ríos Carrillo', 'andrea.rios.0044@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (4, 45, 'José', 'García García', 'jose.garcia.0045@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (4, 46, 'Rosa', 'Díaz López', 'rosa.diaz.0046@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (4, 47, 'Eduardo', 'Ibarra Rodríguez', 'eduardo.ibarra.0047@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (4, 48, 'Ricardo', 'Rodríguez Cruz', 'ricardo.rodriguez.0048@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (5, 49, 'Ana', 'Flores Guzmán', 'ana.flores.0049@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (5, 50, 'Paola', 'Salazar Luna', 'paola.salazar.0050@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (5, 51, 'Ximena', 'Medina Campos', 'ximena.medina.0051@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (5, 52, 'Carmen', 'Torres Salinas', 'carmen.torres.0052@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (5, 53, 'Laura', 'Navarro Cortés', 'laura.navarro.0053@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (5, 54, 'Héctor', 'Pérez Domínguez', 'hector.perez.0054@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (5, 55, 'Daniela', 'Moreno Medina', 'daniela.moreno.0055@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (5, 56, 'Claudia', 'Figueroa Martínez', 'claudia.figueroa.0056@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (5, 57, 'Arturo', 'Gómez Pérez', 'arturo.gomez.0057@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (5, 58, 'Alejandra', 'Ríos Ramírez', 'alejandra.rios.0058@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (5, 59, 'Jorge', 'García Gómez', 'jorge.garcia.0059@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (5, 60, 'Manuel', 'Díaz Reyes', 'manuel.diaz.0060@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (6, 61, 'Valeria', 'Ortiz Rojas', 'valeria.ortiz.0061@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (6, 62, 'Mónica', 'Cortés Ibarra', 'monica.cortes.0062@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (6, 63, 'Beatriz', 'Flores Delgado', 'beatriz.flores.0063@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (6, 64, 'Mariana', 'Salazar Ramos', 'mariana.salazar.0064@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (6, 65, 'Jimena', 'Medina Santos', 'jimena.medina.0065@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (6, 66, 'Alberto', 'Torres Hernández', 'alberto.torres.0066@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (6, 67, 'Karla', 'Navarro González', 'karla.navarro.0067@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (6, 68, 'Isabel', 'Pérez Sánchez', 'isabel.perez.0068@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (6, 69, 'Diego', 'Moreno Flores', 'diego.moreno.0069@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (6, 70, 'Verónica', 'Figueroa Vázquez', 'veronica.figueroa.0070@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (6, 71, 'Héctor', 'Gómez Torres', 'hector.gomez.0071@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (6, 72, 'Miguel', 'Ríos Mendoza', 'miguel.rios.0072@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (7, 73, 'Andrea', 'Campos Cervantes', 'andrea.campos.0073@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (7, 74, 'Guadalupe', 'González Figueroa', 'guadalupe.gonzalez.0074@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (7, 75, 'Rosa', 'Ortiz Carrillo', 'rosa.ortiz.0075@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (7, 76, 'Elena', 'Cortés García', 'elena.cortes.0076@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (7, 77, 'Norma', 'Flores López', 'norma.flores.0077@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (7, 78, 'José', 'Salazar Rodríguez', 'jose.salazar.0078@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (7, 79, 'Adriana', 'Medina Cruz', 'adriana.medina.0079@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (7, 80, 'Ana', 'Torres Morales', 'ana.torres.0080@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (7, 81, 'Ricardo', 'Navarro Jiménez', 'ricardo.navarro.0081@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (7, 82, 'Ximena', 'Pérez Ruiz', 'ximena.perez.0082@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (7, 83, 'Alberto', 'Moreno Ortiz', 'alberto.moreno.0083@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (7, 84, 'Sergio', 'Figueroa Romero', 'sergio.figueroa.0084@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (8, 85, 'Claudia', 'Santos Domínguez', 'claudia.santos.0085@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (8, 86, 'Silvia', 'Jiménez Medina', 'silvia.jimenez.0086@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (8, 87, 'Alejandra', 'Campos Martínez', 'alejandra.campos.0087@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (8, 88, 'Regina', 'González Pérez', 'regina.gonzalez.0088@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (8, 89, 'Sofía', 'Ortiz Ramírez', 'sofia.ortiz.0089@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (8, 90, 'Arturo', 'Cortés Gómez', 'arturo.cortes.0090@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (8, 91, 'Teresa', 'Flores Reyes', 'teresa.flores.0091@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (8, 92, 'Valeria', 'Salazar Díaz', 'valeria.salazar.0092@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (8, 93, 'Manuel', 'Medina Aguilar', 'manuel.medina.0093@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (8, 94, 'Beatriz', 'Torres Castillo', 'beatriz.torres.0094@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (8, 95, 'José', 'Navarro Guzmán', 'jose.navarro.0095@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (8, 96, 'Carlos', 'Pérez Luna', 'carlos.perez.0096@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (9, 97, 'Isabel', 'Cruz Hernández', 'isabel.cruz.0097@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (9, 98, 'Patricia', 'Guzmán González', 'patricia.guzman.0098@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (9, 99, 'Verónica', 'Santos Sánchez', 'veronica.santos.0099@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (9, 100, 'Yolanda', 'Jiménez Flores', 'yolanda.jimenez.0100@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (9, 101, 'Gabriela', 'Campos Vázquez', 'gabriela.campos.0101@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (9, 102, 'Diego', 'González Torres', 'diego.gonzalez.0102@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (9, 103, 'María', 'Ortiz Mendoza', 'maria.ortiz.0103@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (9, 104, 'Andrea', 'Cortés Moreno', 'andrea.cortes.0104@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (9, 105, 'Miguel', 'Flores Álvarez', 'miguel.flores.0105@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (9, 106, 'Rosa', 'Salazar Ríos', 'rosa.salazar.0106@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (9, 107, 'Arturo', 'Medina Rojas', 'arturo.medina.0107@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (9, 108, 'Fernando', 'Torres Ibarra', 'fernando.torres.0108@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (10, 109, 'Ana', 'Aguilar Rodríguez', 'ana.aguilar.0109@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (10, 110, 'Paola', 'Delgado Cruz', 'paola.delgado.0110@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (10, 111, 'Ximena', 'Cruz Morales', 'ximena.cruz.0111@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (10, 112, 'Carmen', 'Guzmán Jiménez', 'carmen.guzman.0112@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (10, 113, 'Laura', 'Santos Ruiz', 'laura.santos.0113@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (10, 114, 'Ricardo', 'Jiménez Ortiz', 'ricardo.jimenez.0114@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (10, 115, 'Daniela', 'Campos Romero', 'daniela.campos.0115@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (10, 116, 'Claudia', 'González Salazar', 'claudia.gonzalez.0116@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (10, 117, 'Sergio', 'Ortiz Vega', 'sergio.ortiz.0117@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (10, 118, 'Alejandra', 'Cortés Navarro', 'alejandra.cortes.0118@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (10, 119, 'Diego', 'Flores Cervantes', 'diego.flores.0119@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (10, 120, 'Francisco', 'Salazar Figueroa', 'francisco.salazar.0120@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (11, 121, 'Valeria', 'Rojas Gómez', 'valeria.rojas.0121@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (11, 122, 'Mónica', 'López Reyes', 'monica.lopez.0122@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (11, 123, 'Beatriz', 'Aguilar Díaz', 'beatriz.aguilar.0123@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (11, 124, 'Mariana', 'Delgado Aguilar', 'mariana.delgado.0124@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (11, 125, 'Jimena', 'Cruz Castillo', 'jimena.cruz.0125@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (11, 126, 'Manuel', 'Guzmán Guzmán', 'manuel.guzman.0126@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (11, 127, 'Karla', 'Santos Luna', 'karla.santos.0127@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (11, 128, 'Isabel', 'Jiménez Campos', 'isabel.jimenez.0128@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (11, 129, 'Carlos', 'Campos Salinas', 'carlos.campos.0129@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (11, 130, 'Verónica', 'González Cortés', 'veronica.gonzalez.0130@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (11, 131, 'Ricardo', 'Ortiz Domínguez', 'ricardo.ortiz.0131@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (11, 132, 'Luis', 'Cortés Medina', 'luis.cortes.0132@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (12, 133, 'Andrea', 'Carrillo Torres', 'andrea.carrillo.0133@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (12, 134, 'Guadalupe', 'Reyes Mendoza', 'guadalupe.reyes.0134@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (12, 135, 'Rosa', 'Rojas Moreno', 'rosa.rojas.0135@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (12, 136, 'Elena', 'López Álvarez', 'elena.lopez.0136@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (12, 137, 'Norma', 'Aguilar Ríos', 'norma.aguilar.0137@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (12, 138, 'Miguel', 'Delgado Rojas', 'miguel.delgado.0138@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (12, 139, 'Adriana', 'Cruz Ibarra', 'adriana.cruz.0139@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (12, 140, 'Ana', 'Guzmán Delgado', 'ana.guzman.0140@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (12, 141, 'Fernando', 'Santos Ramos', 'fernando.santos.0141@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (12, 142, 'Ximena', 'Jiménez Santos', 'ximena.jimenez.0142@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (12, 143, 'Manuel', 'Campos Hernández', 'manuel.campos.0143@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (12, 144, 'Raúl', 'González González', 'raul.gonzalez.0144@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (13, 145, 'Claudia', 'Ramírez Ortiz', 'claudia.ramirez.0145@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (13, 146, 'Silvia', 'Álvarez Romero', 'silvia.alvarez.0146@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (13, 147, 'Alejandra', 'Carrillo Salazar', 'alejandra.carrillo.0147@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (13, 148, 'Regina', 'Reyes Vega', 'regina.reyes.0148@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (13, 149, 'Sofía', 'Rojas Navarro', 'sofia.rojas.0149@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (13, 150, 'Sergio', 'López Cervantes', 'sergio.lopez.0150@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (13, 151, 'Teresa', 'Aguilar Figueroa', 'teresa.aguilar.0151@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (13, 152, 'Valeria', 'Delgado Carrillo', 'valeria.delgado.0152@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (13, 153, 'Francisco', 'Cruz García', 'francisco.cruz.0153@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (13, 154, 'Beatriz', 'Guzmán López', 'beatriz.guzman.0154@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (13, 155, 'Miguel', 'Santos Rodríguez', 'miguel.santos.0155@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (13, 156, 'Juan', 'Jiménez Cruz', 'juan.jimenez.0156@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (14, 157, 'Isabel', 'Mendoza Guzmán', 'isabel.mendoza.0157@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (14, 158, 'Patricia', 'Cervantes Luna', 'patricia.cervantes.0158@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (14, 159, 'Verónica', 'Ramírez Campos', 'veronica.ramirez.0159@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (14, 160, 'Yolanda', 'Álvarez Salinas', 'yolanda.alvarez.0160@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (14, 161, 'Gabriela', 'Carrillo Cortés', 'gabriela.carrillo.0161@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (14, 162, 'Carlos', 'Reyes Domínguez', 'carlos.reyes.0162@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (14, 163, 'María', 'Rojas Medina', 'maria.rojas.0163@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (14, 164, 'Andrea', 'López Martínez', 'andrea.lopez.0164@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (14, 165, 'Luis', 'Aguilar Pérez', 'luis.aguilar.0165@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (14, 166, 'Rosa', 'Delgado Ramírez', 'rosa.delgado.0166@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (14, 167, 'Sergio', 'Cruz Gómez', 'sergio.cruz.0167@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (14, 168, 'Roberto', 'Guzmán Reyes', 'roberto.guzman.0168@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (15, 169, 'Ana', 'Vega Rojas', 'ana.vega.0169@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (15, 170, 'Paola', 'Martínez Ibarra', 'paola.martinez.0170@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (15, 171, 'Ximena', 'Mendoza Delgado', 'ximena.mendoza.0171@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (15, 172, 'Carmen', 'Cervantes Ramos', 'carmen.cervantes.0172@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (15, 173, 'Laura', 'Ramírez Santos', 'laura.ramirez.0173@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (15, 174, 'Fernando', 'Álvarez Hernández', 'fernando.alvarez.0174@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (15, 175, 'Daniela', 'Carrillo González', 'daniela.carrillo.0175@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (15, 176, 'Claudia', 'Reyes Sánchez', 'claudia.reyes.0176@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (15, 177, 'Raúl', 'Rojas Flores', 'raul.rojas.0177@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (15, 178, 'Alejandra', 'López Vázquez', 'alejandra.lopez.0178@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (15, 179, 'Carlos', 'Aguilar Torres', 'carlos.aguilar.0179@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (15, 180, 'Eduardo', 'Delgado Mendoza', 'eduardo.delgado.0180@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (16, 181, 'Valeria', 'Domínguez Cervantes', 'valeria.dominguez.0181@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (16, 182, 'Mónica', 'Vázquez Figueroa', 'monica.vazquez.0182@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (16, 183, 'Beatriz', 'Vega Carrillo', 'beatriz.vega.0183@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (16, 184, 'Mariana', 'Martínez García', 'mariana.martinez.0184@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (16, 185, 'Jimena', 'Mendoza López', 'jimena.mendoza.0185@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (16, 186, 'Francisco', 'Cervantes Rodríguez', 'francisco.cervantes.0186@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (16, 187, 'Karla', 'Ramírez Cruz', 'karla.ramirez.0187@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (16, 188, 'Isabel', 'Álvarez Morales', 'isabel.alvarez.0188@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (16, 189, 'Juan', 'Carrillo Jiménez', 'juan.carrillo.0189@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (16, 190, 'Verónica', 'Reyes Ruiz', 'veronica.reyes.0190@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (16, 191, 'Fernando', 'Rojas Ortiz', 'fernando.rojas.0191@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (16, 192, 'Jorge', 'López Romero', 'jorge.lopez.0192@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (17, 193, 'Andrea', 'Sánchez Domínguez', 'andrea.sanchez.0193@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (17, 194, 'Guadalupe', 'Romero Medina', 'guadalupe.romero.0194@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (17, 195, 'Rosa', 'Domínguez Martínez', 'rosa.dominguez.0195@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (17, 196, 'Elena', 'Vázquez Pérez', 'elena.vazquez.0196@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (17, 197, 'Norma', 'Vega Ramírez', 'norma.vega.0197@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (17, 198, 'Luis', 'Martínez Gómez', 'luis.martinez.0198@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (17, 199, 'Adriana', 'Mendoza Reyes', 'adriana.mendoza.0199@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (17, 200, 'Ana', 'Cervantes Díaz', 'ana.cervantes.0200@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (17, 201, 'Roberto', 'Ramírez Aguilar', 'roberto.ramirez.0201@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (17, 202, 'Ximena', 'Álvarez Castillo', 'ximena.alvarez.0202@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (17, 203, 'Francisco', 'Carrillo Guzmán', 'francisco.carrillo.0203@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (17, 204, 'Héctor', 'Reyes Luna', 'hector.reyes.0204@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (18, 205, 'Claudia', 'Ruiz Hernández', 'claudia.ruiz.0205@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (18, 206, 'Silvia', 'Salinas González', 'silvia.salinas.0206@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (18, 207, 'Alejandra', 'Sánchez Sánchez', 'alejandra.sanchez.0207@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (18, 208, 'Regina', 'Romero Flores', 'regina.romero.0208@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (18, 209, 'Sofía', 'Domínguez Vázquez', 'sofia.dominguez.0209@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (18, 210, 'Raúl', 'Vázquez Torres', 'raul.vazquez.0210@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (18, 211, 'Teresa', 'Vega Mendoza', 'teresa.vega.0211@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (18, 212, 'Valeria', 'Martínez Moreno', 'valeria.martinez.0212@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (18, 213, 'Eduardo', 'Mendoza Álvarez', 'eduardo.mendoza.0213@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (18, 214, 'Beatriz', 'Cervantes Ríos', 'beatriz.cervantes.0214@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (18, 215, 'Luis', 'Ramírez Rojas', 'luis.ramirez.0215@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (18, 216, 'Alberto', 'Álvarez Ibarra', 'alberto.alvarez.0216@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (19, 217, 'Isabel', 'Luna Rodríguez', 'isabel.luna.0217@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (19, 218, 'Patricia', 'Hernández Cruz', 'patricia.hernandez.0218@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (19, 219, 'Verónica', 'Ruiz Morales', 'veronica.ruiz.0219@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (19, 220, 'Yolanda', 'Salinas Jiménez', 'yolanda.salinas.0220@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (19, 221, 'Gabriela', 'Sánchez Ruiz', 'gabriela.sanchez.0221@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (19, 222, 'Juan', 'Romero Ortiz', 'juan.romero.0222@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (19, 223, 'María', 'Domínguez Romero', 'maria.dominguez.0223@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (19, 224, 'Andrea', 'Vázquez Salazar', 'andrea.vazquez.0224@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (19, 225, 'Jorge', 'Vega Vega', 'jorge.vega.0225@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (19, 226, 'Rosa', 'Martínez Navarro', 'rosa.martinez.0226@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (19, 227, 'Raúl', 'Mendoza Cervantes', 'raul.mendoza.0227@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (19, 228, 'José', 'Cervantes Figueroa', 'jose.cervantes.0228@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (20, 229, 'Ana', 'Ramos Gómez', 'ana.ramos.0229@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (20, 230, 'Paola', 'Morales Reyes', 'paola.morales.0230@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (20, 231, 'Ximena', 'Luna Díaz', 'ximena.luna.0231@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (20, 232, 'Carmen', 'Hernández Aguilar', 'carmen.hernandez.0232@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (20, 233, 'Laura', 'Ruiz Castillo', 'laura.ruiz.0233@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (20, 234, 'Roberto', 'Salinas Guzmán', 'roberto.salinas.0234@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (20, 235, 'Daniela', 'Sánchez Luna', 'daniela.sanchez.0235@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (20, 236, 'Claudia', 'Romero Campos', 'claudia.romero.0236@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (20, 237, 'Héctor', 'Domínguez Salinas', 'hector.dominguez.0237@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (20, 238, 'Alejandra', 'Vázquez Cortés', 'alejandra.vazquez.0238@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (20, 239, 'Juan', 'Vega Domínguez', 'juan.vega.0239@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (20, 240, 'Arturo', 'Martínez Medina', 'arturo.martinez.0240@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (21, 241, 'Valeria', 'Rodríguez Torres', 'valeria.rodriguez.0241@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (21, 242, 'Mónica', 'Castillo Mendoza', 'monica.castillo.0242@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (21, 243, 'Beatriz', 'Ramos Moreno', 'beatriz.ramos.0243@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (21, 244, 'Mariana', 'Morales Álvarez', 'mariana.morales.0244@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (21, 245, 'Jimena', 'Luna Ríos', 'jimena.luna.0245@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (21, 246, 'Eduardo', 'Hernández Rojas', 'eduardo.hernandez.0246@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (21, 247, 'Karla', 'Ruiz Ibarra', 'karla.ruiz.0247@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (21, 248, 'Isabel', 'Salinas Delgado', 'isabel.salinas.0248@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (21, 249, 'Alberto', 'Sánchez Ramos', 'alberto.sanchez.0249@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (21, 250, 'Verónica', 'Romero Santos', 'veronica.romero.0250@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (21, 251, 'Roberto', 'Domínguez Hernández', 'roberto.dominguez.0251@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (21, 252, 'Diego', 'Vázquez González', 'diego.vazquez.0252@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (22, 253, 'Andrea', 'Díaz Ortiz', 'andrea.diaz.0253@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (22, 254, 'Guadalupe', 'Ibarra Romero', 'guadalupe.ibarra.0254@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (22, 255, 'Rosa', 'Rodríguez Salazar', 'rosa.rodriguez.0255@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (22, 256, 'Elena', 'Castillo Vega', 'elena.castillo.0256@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (22, 257, 'Norma', 'Ramos Navarro', 'norma.ramos.0257@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (22, 258, 'Jorge', 'Morales Cervantes', 'jorge.morales.0258@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (22, 259, 'Adriana', 'Luna Figueroa', 'adriana.luna.0259@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (22, 260, 'Ana', 'Hernández Carrillo', 'ana.hernandez.0260@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (22, 261, 'José', 'Ruiz García', 'jose.ruiz.0261@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (22, 262, 'Ximena', 'Salinas López', 'ximena.salinas.0262@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (22, 263, 'Eduardo', 'Sánchez Rodríguez', 'eduardo.sanchez.0263@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (22, 264, 'Ricardo', 'Romero Cruz', 'ricardo.romero.0264@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (23, 265, 'Claudia', 'Ríos Guzmán', 'claudia.rios.0265@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (23, 266, 'Silvia', 'García Luna', 'silvia.garcia.0266@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (23, 267, 'Alejandra', 'Díaz Campos', 'alejandra.diaz.0267@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (23, 268, 'Regina', 'Ibarra Salinas', 'regina.ibarra.0268@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (23, 269, 'Sofía', 'Rodríguez Cortés', 'sofia.rodriguez.0269@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (23, 270, 'Héctor', 'Castillo Domínguez', 'hector.castillo.0270@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (23, 271, 'Teresa', 'Ramos Medina', 'teresa.ramos.0271@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (23, 272, 'Valeria', 'Morales Martínez', 'valeria.morales.0272@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (23, 273, 'Arturo', 'Luna Pérez', 'arturo.luna.0273@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (23, 274, 'Beatriz', 'Hernández Ramírez', 'beatriz.hernandez.0274@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (23, 275, 'Jorge', 'Ruiz Gómez', 'jorge.ruiz.0275@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (23, 276, 'Manuel', 'Salinas Reyes', 'manuel.salinas.0276@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (24, 277, 'Isabel', 'Figueroa Rojas', 'isabel.figueroa.0277@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (24, 278, 'Patricia', 'Gómez Ibarra', 'patricia.gomez.0278@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (24, 279, 'Verónica', 'Ríos Delgado', 'veronica.rios.0279@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (24, 280, 'Yolanda', 'García Ramos', 'yolanda.garcia.0280@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (24, 281, 'Gabriela', 'Díaz Santos', 'gabriela.diaz.0281@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (24, 282, 'Alberto', 'Ibarra Hernández', 'alberto.ibarra.0282@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (24, 283, 'María', 'Rodríguez González', 'maria.rodriguez.0283@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (24, 284, 'Andrea', 'Castillo Sánchez', 'andrea.castillo.0284@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (24, 285, 'Diego', 'Ramos Flores', 'diego.ramos.0285@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (24, 286, 'Rosa', 'Morales Vázquez', 'rosa.morales.0286@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (24, 287, 'Héctor', 'Luna Torres', 'hector.luna.0287@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (24, 288, 'Miguel', 'Hernández Mendoza', 'miguel.hernandez.0288@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (25, 289, 'Ana', 'Pérez Cervantes', 'ana.perez.0289@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (25, 290, 'Paola', 'Moreno Figueroa', 'paola.moreno.0290@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (25, 291, 'Ximena', 'Figueroa Carrillo', 'ximena.figueroa.0291@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (25, 292, 'Carmen', 'Gómez García', 'carmen.gomez.0292@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (25, 293, 'Laura', 'Ríos López', 'laura.rios.0293@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (25, 294, 'José', 'García Rodríguez', 'jose.garcia.0294@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (25, 295, 'Daniela', 'Díaz Cruz', 'daniela.diaz.0295@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (25, 296, 'Claudia', 'Ibarra Morales', 'claudia.ibarra.0296@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (25, 297, 'Ricardo', 'Rodríguez Jiménez', 'ricardo.rodriguez.0297@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (25, 298, 'Alejandra', 'Castillo Ruiz', 'alejandra.castillo.0298@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (25, 299, 'Alberto', 'Ramos Ortiz', 'alberto.ramos.0299@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (25, 300, 'Sergio', 'Morales Romero', 'sergio.morales.0300@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (26, 301, 'Valeria', 'Torres Domínguez', 'valeria.torres.0301@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (26, 302, 'Mónica', 'Navarro Medina', 'monica.navarro.0302@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (26, 303, 'Beatriz', 'Pérez Martínez', 'beatriz.perez.0303@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (26, 304, 'Mariana', 'Moreno Pérez', 'mariana.moreno.0304@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (26, 305, 'Jimena', 'Figueroa Ramírez', 'jimena.figueroa.0305@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (26, 306, 'Arturo', 'Gómez Gómez', 'arturo.gomez.0306@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (26, 307, 'Karla', 'Ríos Reyes', 'karla.rios.0307@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (26, 308, 'Isabel', 'García Díaz', 'isabel.garcia.0308@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (26, 309, 'Manuel', 'Díaz Aguilar', 'manuel.diaz.0309@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (26, 310, 'Verónica', 'Ibarra Castillo', 'veronica.ibarra.0310@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (26, 311, 'José', 'Rodríguez Guzmán', 'jose.rodriguez.0311@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (26, 312, 'Carlos', 'Castillo Luna', 'carlos.castillo.0312@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (27, 313, 'Andrea', 'Salazar Hernández', 'andrea.salazar.0313@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (27, 314, 'Guadalupe', 'Medina González', 'guadalupe.medina.0314@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (27, 315, 'Rosa', 'Torres Sánchez', 'rosa.torres.0315@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (27, 316, 'Elena', 'Navarro Flores', 'elena.navarro.0316@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (27, 317, 'Norma', 'Pérez Vázquez', 'norma.perez.0317@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (27, 318, 'Diego', 'Moreno Torres', 'diego.moreno.0318@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (27, 319, 'Adriana', 'Figueroa Mendoza', 'adriana.figueroa.0319@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (27, 320, 'Ana', 'Gómez Moreno', 'ana.gomez.0320@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (27, 321, 'Miguel', 'Ríos Álvarez', 'miguel.rios.0321@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (27, 322, 'Ximena', 'García Ríos', 'ximena.garcia.0322@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (27, 323, 'Arturo', 'Díaz Rojas', 'arturo.diaz.0323@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (27, 324, 'Fernando', 'Ibarra Ibarra', 'fernando.ibarra.0324@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (28, 325, 'Claudia', 'Cortés Rodríguez', 'claudia.cortes.0325@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (28, 326, 'Silvia', 'Flores Cruz', 'silvia.flores.0326@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (28, 327, 'Alejandra', 'Salazar Morales', 'alejandra.salazar.0327@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (28, 328, 'Regina', 'Medina Jiménez', 'regina.medina.0328@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (28, 329, 'Sofía', 'Torres Ruiz', 'sofia.torres.0329@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (28, 330, 'Ricardo', 'Navarro Ortiz', 'ricardo.navarro.0330@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (28, 331, 'Teresa', 'Pérez Romero', 'teresa.perez.0331@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (28, 332, 'Valeria', 'Moreno Salazar', 'valeria.moreno.0332@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (28, 333, 'Sergio', 'Figueroa Vega', 'sergio.figueroa.0333@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (28, 334, 'Beatriz', 'Gómez Navarro', 'beatriz.gomez.0334@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (28, 335, 'Diego', 'Ríos Cervantes', 'diego.rios.0335@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (28, 336, 'Francisco', 'García Figueroa', 'francisco.garcia.0336@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (29, 337, 'Isabel', 'González Gómez', 'isabel.gonzalez.0337@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (29, 338, 'Patricia', 'Ortiz Reyes', 'patricia.ortiz.0338@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (29, 339, 'Verónica', 'Cortés Díaz', 'veronica.cortes.0339@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (29, 340, 'Yolanda', 'Flores Aguilar', 'yolanda.flores.0340@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (29, 341, 'Gabriela', 'Salazar Castillo', 'gabriela.salazar.0341@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (29, 342, 'Manuel', 'Medina Guzmán', 'manuel.medina.0342@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (29, 343, 'María', 'Torres Luna', 'maria.torres.0343@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (29, 344, 'Andrea', 'Navarro Campos', 'andrea.navarro.0344@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (29, 345, 'Carlos', 'Pérez Salinas', 'carlos.perez.0345@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (29, 346, 'Rosa', 'Moreno Cortés', 'rosa.moreno.0346@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (29, 347, 'Ricardo', 'Figueroa Domínguez', 'ricardo.figueroa.0347@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (29, 348, 'Luis', 'Gómez Medina', 'luis.gomez.0348@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (30, 349, 'Ana', 'Jiménez Torres', 'ana.jimenez.0349@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (30, 350, 'Paola', 'Campos Mendoza', 'paola.campos.0350@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (30, 351, 'Ximena', 'González Moreno', 'ximena.gonzalez.0351@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (30, 352, 'Carmen', 'Ortiz Álvarez', 'carmen.ortiz.0352@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (30, 353, 'Laura', 'Cortés Ríos', 'laura.cortes.0353@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (30, 354, 'Miguel', 'Flores Rojas', 'miguel.flores.0354@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (30, 355, 'Daniela', 'Salazar Ibarra', 'daniela.salazar.0355@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (30, 356, 'Claudia', 'Medina Delgado', 'claudia.medina.0356@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (30, 357, 'Fernando', 'Torres Ramos', 'fernando.torres.0357@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (30, 358, 'Alejandra', 'Navarro Santos', 'alejandra.navarro.0358@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (30, 359, 'Manuel', 'Pérez Hernández', 'manuel.perez.0359@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (30, 360, 'Raúl', 'Moreno González', 'raul.moreno.0360@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (31, 361, 'Valeria', 'Guzmán Ortiz', 'valeria.guzman.0361@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (31, 362, 'Mónica', 'Santos Romero', 'monica.santos.0362@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (31, 363, 'Beatriz', 'Jiménez Salazar', 'beatriz.jimenez.0363@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (31, 364, 'Mariana', 'Campos Vega', 'mariana.campos.0364@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (31, 365, 'Jimena', 'González Navarro', 'jimena.gonzalez.0365@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (31, 366, 'Sergio', 'Ortiz Cervantes', 'sergio.ortiz.0366@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (31, 367, 'Karla', 'Cortés Figueroa', 'karla.cortes.0367@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (31, 368, 'Isabel', 'Flores Carrillo', 'isabel.flores.0368@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (31, 369, 'Francisco', 'Salazar García', 'francisco.salazar.0369@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (31, 370, 'Verónica', 'Medina López', 'veronica.medina.0370@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (31, 371, 'Miguel', 'Torres Rodríguez', 'miguel.torres.0371@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (31, 372, 'Juan', 'Navarro Cruz', 'juan.navarro.0372@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (32, 373, 'Andrea', 'Delgado Guzmán', 'andrea.delgado.0373@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (32, 374, 'Guadalupe', 'Cruz Luna', 'guadalupe.cruz.0374@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (32, 375, 'Rosa', 'Guzmán Campos', 'rosa.guzman.0375@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (32, 376, 'Elena', 'Santos Salinas', 'elena.santos.0376@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (32, 377, 'Norma', 'Jiménez Cortés', 'norma.jimenez.0377@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (32, 378, 'Carlos', 'Campos Domínguez', 'carlos.campos.0378@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (32, 379, 'Adriana', 'González Medina', 'adriana.gonzalez.0379@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (32, 380, 'Ana', 'Ortiz Martínez', 'ana.ortiz.0380@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (32, 381, 'Luis', 'Cortés Pérez', 'luis.cortes.0381@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (32, 382, 'Ximena', 'Flores Ramírez', 'ximena.flores.0382@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (32, 383, 'Sergio', 'Salazar Gómez', 'sergio.salazar.0383@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (32, 384, 'Roberto', 'Medina Reyes', 'roberto.medina.0384@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (33, 385, 'Claudia', 'López Rojas', 'claudia.lopez.0385@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (33, 386, 'Silvia', 'Aguilar Ibarra', 'silvia.aguilar.0386@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (33, 387, 'Alejandra', 'Delgado Delgado', 'alejandra.delgado.0387@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (33, 388, 'Regina', 'Cruz Ramos', 'regina.cruz.0388@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (33, 389, 'Sofía', 'Guzmán Santos', 'sofia.guzman.0389@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (33, 390, 'Fernando', 'Santos Hernández', 'fernando.santos.0390@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (33, 391, 'Teresa', 'Jiménez González', 'teresa.jimenez.0391@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (33, 392, 'Valeria', 'Campos Sánchez', 'valeria.campos.0392@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (33, 393, 'Raúl', 'González Flores', 'raul.gonzalez.0393@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (33, 394, 'Beatriz', 'Ortiz Vázquez', 'beatriz.ortiz.0394@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (33, 395, 'Carlos', 'Cortés Torres', 'carlos.cortes.0395@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (33, 396, 'Eduardo', 'Flores Mendoza', 'eduardo.flores.0396@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (34, 397, 'Isabel', 'Reyes Cervantes', 'isabel.reyes.0397@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (34, 398, 'Patricia', 'Rojas Figueroa', 'patricia.rojas.0398@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (34, 399, 'Verónica', 'López Carrillo', 'veronica.lopez.0399@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (34, 400, 'Yolanda', 'Aguilar García', 'yolanda.aguilar.0400@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (34, 401, 'Gabriela', 'Delgado López', 'gabriela.delgado.0401@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (34, 402, 'Francisco', 'Cruz Rodríguez', 'francisco.cruz.0402@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (34, 403, 'María', 'Guzmán Cruz', 'maria.guzman.0403@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (34, 404, 'Andrea', 'Santos Morales', 'andrea.santos.0404@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (34, 405, 'Juan', 'Jiménez Jiménez', 'juan.jimenez.0405@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (34, 406, 'Rosa', 'Campos Ruiz', 'rosa.campos.0406@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (34, 407, 'Fernando', 'González Ortiz', 'fernando.gonzalez.0407@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (34, 408, 'Jorge', 'Ortiz Romero', 'jorge.ortiz.0408@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (35, 409, 'Ana', 'Álvarez Domínguez', 'ana.alvarez.0409@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (35, 410, 'Paola', 'Carrillo Medina', 'paola.carrillo.0410@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (35, 411, 'Ximena', 'Reyes Martínez', 'ximena.reyes.0411@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (35, 412, 'Carmen', 'Rojas Pérez', 'carmen.rojas.0412@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (35, 413, 'Laura', 'López Ramírez', 'laura.lopez.0413@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (35, 414, 'Luis', 'Aguilar Gómez', 'luis.aguilar.0414@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (35, 415, 'Daniela', 'Delgado Reyes', 'daniela.delgado.0415@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (35, 416, 'Claudia', 'Cruz Díaz', 'claudia.cruz.0416@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (35, 417, 'Roberto', 'Guzmán Aguilar', 'roberto.guzman.0417@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (35, 418, 'Alejandra', 'Santos Castillo', 'alejandra.santos.0418@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (35, 419, 'Francisco', 'Jiménez Guzmán', 'francisco.jimenez.0419@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (35, 420, 'Héctor', 'Campos Luna', 'hector.campos.0420@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (36, 421, 'Valeria', 'Cervantes Hernández', 'valeria.cervantes.0421@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (36, 422, 'Mónica', 'Ramírez González', 'monica.ramirez.0422@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (36, 423, 'Beatriz', 'Álvarez Sánchez', 'beatriz.alvarez.0423@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (36, 424, 'Mariana', 'Carrillo Flores', 'mariana.carrillo.0424@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (36, 425, 'Jimena', 'Reyes Vázquez', 'jimena.reyes.0425@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (36, 426, 'Raúl', 'Rojas Torres', 'raul.rojas.0426@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (36, 427, 'Karla', 'López Mendoza', 'karla.lopez.0427@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (36, 428, 'Isabel', 'Aguilar Moreno', 'isabel.aguilar.0428@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (36, 429, 'Eduardo', 'Delgado Álvarez', 'eduardo.delgado.0429@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (36, 430, 'Verónica', 'Cruz Ríos', 'veronica.cruz.0430@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (36, 431, 'Luis', 'Guzmán Rojas', 'luis.guzman.0431@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (36, 432, 'Alberto', 'Santos Ibarra', 'alberto.santos.0432@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (37, 433, 'Andrea', 'Martínez Rodríguez', 'andrea.martinez.0433@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (37, 434, 'Guadalupe', 'Mendoza Cruz', 'guadalupe.mendoza.0434@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (37, 435, 'Rosa', 'Cervantes Morales', 'rosa.cervantes.0435@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (37, 436, 'Elena', 'Ramírez Jiménez', 'elena.ramirez.0436@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (37, 437, 'Norma', 'Álvarez Ruiz', 'norma.alvarez.0437@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (37, 438, 'Juan', 'Carrillo Ortiz', 'juan.carrillo.0438@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (37, 439, 'Adriana', 'Reyes Romero', 'adriana.reyes.0439@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (37, 440, 'Ana', 'Rojas Salazar', 'ana.rojas.0440@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (37, 441, 'Jorge', 'López Vega', 'jorge.lopez.0441@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (37, 442, 'Ximena', 'Aguilar Navarro', 'ximena.aguilar.0442@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (37, 443, 'Raúl', 'Delgado Cervantes', 'raul.delgado.0443@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (37, 444, 'José', 'Cruz Figueroa', 'jose.cruz.0444@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (38, 445, 'Claudia', 'Vázquez Gómez', 'claudia.vazquez.0445@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (38, 446, 'Silvia', 'Vega Reyes', 'silvia.vega.0446@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (38, 447, 'Alejandra', 'Martínez Díaz', 'alejandra.martinez.0447@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (38, 448, 'Regina', 'Mendoza Aguilar', 'regina.mendoza.0448@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (38, 449, 'Sofía', 'Cervantes Castillo', 'sofia.cervantes.0449@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (38, 450, 'Roberto', 'Ramírez Guzmán', 'roberto.ramirez.0450@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (38, 451, 'Teresa', 'Álvarez Luna', 'teresa.alvarez.0451@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (38, 452, 'Valeria', 'Carrillo Campos', 'valeria.carrillo.0452@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (38, 453, 'Héctor', 'Reyes Salinas', 'hector.reyes.0453@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (38, 454, 'Beatriz', 'Rojas Cortés', 'beatriz.rojas.0454@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (38, 455, 'Juan', 'López Domínguez', 'juan.lopez.0455@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (38, 456, 'Arturo', 'Aguilar Medina', 'arturo.aguilar.0456@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (39, 457, 'Isabel', 'Romero Torres', 'isabel.romero.0457@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (39, 458, 'Patricia', 'Domínguez Mendoza', 'patricia.dominguez.0458@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (39, 459, 'Verónica', 'Vázquez Moreno', 'veronica.vazquez.0459@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (39, 460, 'Yolanda', 'Vega Álvarez', 'yolanda.vega.0460@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (39, 461, 'Gabriela', 'Martínez Ríos', 'gabriela.martinez.0461@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (39, 462, 'Eduardo', 'Mendoza Rojas', 'eduardo.mendoza.0462@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (39, 463, 'María', 'Cervantes Ibarra', 'maria.cervantes.0463@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (39, 464, 'Andrea', 'Ramírez Delgado', 'andrea.ramirez.0464@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (39, 465, 'Alberto', 'Álvarez Ramos', 'alberto.alvarez.0465@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (39, 466, 'Rosa', 'Carrillo Santos', 'rosa.carrillo.0466@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (39, 467, 'Roberto', 'Reyes Hernández', 'roberto.reyes.0467@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (39, 468, 'Diego', 'Rojas González', 'diego.rojas.0468@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (40, 469, 'Ana', 'Salinas Ortiz', 'ana.salinas.0469@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (40, 470, 'Paola', 'Sánchez Romero', 'paola.sanchez.0470@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (40, 471, 'Ximena', 'Romero Salazar', 'ximena.romero.0471@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (40, 472, 'Carmen', 'Domínguez Vega', 'carmen.dominguez.0472@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (40, 473, 'Laura', 'Vázquez Navarro', 'laura.vazquez.0473@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (40, 474, 'Jorge', 'Vega Cervantes', 'jorge.vega.0474@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (40, 475, 'Daniela', 'Martínez Figueroa', 'daniela.martinez.0475@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (40, 476, 'Claudia', 'Mendoza Carrillo', 'claudia.mendoza.0476@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (40, 477, 'José', 'Cervantes García', 'jose.cervantes.0477@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (40, 478, 'Alejandra', 'Ramírez López', 'alejandra.ramirez.0478@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (40, 479, 'Eduardo', 'Álvarez Rodríguez', 'eduardo.alvarez.0479@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (40, 480, 'Ricardo', 'Carrillo Cruz', 'ricardo.carrillo.0480@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (41, 481, 'Valeria', 'Hernández Guzmán', 'valeria.hernandez.0481@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (41, 482, 'Mónica', 'Ruiz Luna', 'monica.ruiz.0482@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (41, 483, 'Beatriz', 'Salinas Campos', 'beatriz.salinas.0483@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (41, 484, 'Mariana', 'Sánchez Salinas', 'mariana.sanchez.0484@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (41, 485, 'Jimena', 'Romero Cortés', 'jimena.romero.0485@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (41, 486, 'Héctor', 'Domínguez Domínguez', 'hector.dominguez.0486@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (41, 487, 'Karla', 'Vázquez Medina', 'karla.vazquez.0487@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (41, 488, 'Isabel', 'Vega Martínez', 'isabel.vega.0488@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (41, 489, 'Arturo', 'Martínez Pérez', 'arturo.martinez.0489@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (41, 490, 'Verónica', 'Mendoza Ramírez', 'veronica.mendoza.0490@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (41, 491, 'Jorge', 'Cervantes Gómez', 'jorge.cervantes.0491@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (41, 492, 'Manuel', 'Ramírez Reyes', 'manuel.ramirez.0492@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (42, 493, 'Andrea', 'Morales Rojas', 'andrea.morales.0493@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (42, 494, 'Guadalupe', 'Luna Ibarra', 'guadalupe.luna.0494@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (42, 495, 'Rosa', 'Hernández Delgado', 'rosa.hernandez.0495@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (42, 496, 'Elena', 'Ruiz Ramos', 'elena.ruiz.0496@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (42, 497, 'Norma', 'Salinas Santos', 'norma.salinas.0497@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (42, 498, 'Alberto', 'Sánchez Hernández', 'alberto.sanchez.0498@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (42, 499, 'Adriana', 'Romero González', 'adriana.romero.0499@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (42, 500, 'Ana', 'Domínguez Sánchez', 'ana.dominguez.0500@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (42, 501, 'Diego', 'Vázquez Flores', 'diego.vazquez.0501@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (42, 502, 'Ximena', 'Vega Vázquez', 'ximena.vega.0502@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (42, 503, 'Héctor', 'Martínez Torres', 'hector.martinez.0503@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (42, 504, 'Miguel', 'Mendoza Mendoza', 'miguel.mendoza.0504@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (43, 505, 'Claudia', 'Castillo Cervantes', 'claudia.castillo.0505@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (43, 506, 'Silvia', 'Ramos Figueroa', 'silvia.ramos.0506@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (43, 507, 'Alejandra', 'Morales Carrillo', 'alejandra.morales.0507@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (43, 508, 'Regina', 'Luna García', 'regina.luna.0508@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (43, 509, 'Sofía', 'Hernández López', 'sofia.hernandez.0509@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (43, 510, 'José', 'Ruiz Rodríguez', 'jose.ruiz.0510@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (43, 511, 'Teresa', 'Salinas Cruz', 'teresa.salinas.0511@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (43, 512, 'Valeria', 'Sánchez Morales', 'valeria.sanchez.0512@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (43, 513, 'Ricardo', 'Romero Jiménez', 'ricardo.romero.0513@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (43, 514, 'Beatriz', 'Domínguez Ruiz', 'beatriz.dominguez.0514@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (43, 515, 'Alberto', 'Vázquez Ortiz', 'alberto.vazquez.0515@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (43, 516, 'Sergio', 'Vega Romero', 'sergio.vega.0516@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (44, 517, 'Isabel', 'Ibarra Domínguez', 'isabel.ibarra.0517@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (44, 518, 'Patricia', 'Rodríguez Medina', 'patricia.rodriguez.0518@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (44, 519, 'Verónica', 'Castillo Martínez', 'veronica.castillo.0519@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (44, 520, 'Yolanda', 'Ramos Pérez', 'yolanda.ramos.0520@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (44, 521, 'Gabriela', 'Morales Ramírez', 'gabriela.morales.0521@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (44, 522, 'Arturo', 'Luna Gómez', 'arturo.luna.0522@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (44, 523, 'María', 'Hernández Reyes', 'maria.hernandez.0523@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (44, 524, 'Andrea', 'Ruiz Díaz', 'andrea.ruiz.0524@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (44, 525, 'Manuel', 'Salinas Aguilar', 'manuel.salinas.0525@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (44, 526, 'Rosa', 'Sánchez Castillo', 'rosa.sanchez.0526@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (44, 527, 'José', 'Romero Guzmán', 'jose.romero.0527@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (44, 528, 'Carlos', 'Domínguez Luna', 'carlos.dominguez.0528@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (45, 529, 'Ana', 'García Hernández', 'ana.garcia.0529@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (45, 530, 'Paola', 'Díaz González', 'paola.diaz.0530@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (45, 531, 'Ximena', 'Ibarra Sánchez', 'ximena.ibarra.0531@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (45, 532, 'Carmen', 'Rodríguez Flores', 'carmen.rodriguez.0532@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (45, 533, 'Laura', 'Castillo Vázquez', 'laura.castillo.0533@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (45, 534, 'Diego', 'Ramos Torres', 'diego.ramos.0534@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (45, 535, 'Daniela', 'Morales Mendoza', 'daniela.morales.0535@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (45, 536, 'Claudia', 'Luna Moreno', 'claudia.luna.0536@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (45, 537, 'Miguel', 'Hernández Álvarez', 'miguel.hernandez.0537@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (45, 538, 'Alejandra', 'Ruiz Ríos', 'alejandra.ruiz.0538@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (45, 539, 'Arturo', 'Salinas Rojas', 'arturo.salinas.0539@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (45, 540, 'Fernando', 'Sánchez Ibarra', 'fernando.sanchez.0540@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (46, 541, 'Valeria', 'Gómez Rodríguez', 'valeria.gomez.0541@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (46, 542, 'Mónica', 'Ríos Cruz', 'monica.rios.0542@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (46, 543, 'Beatriz', 'García Morales', 'beatriz.garcia.0543@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (46, 544, 'Mariana', 'Díaz Jiménez', 'mariana.diaz.0544@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (46, 545, 'Jimena', 'Ibarra Ruiz', 'jimena.ibarra.0545@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (46, 546, 'Ricardo', 'Rodríguez Ortiz', 'ricardo.rodriguez.0546@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (46, 547, 'Karla', 'Castillo Romero', 'karla.castillo.0547@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (46, 548, 'Isabel', 'Ramos Salazar', 'isabel.ramos.0548@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (46, 549, 'Sergio', 'Morales Vega', 'sergio.morales.0549@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (46, 550, 'Verónica', 'Luna Navarro', 'veronica.luna.0550@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (46, 551, 'Diego', 'Hernández Cervantes', 'diego.hernandez.0551@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (46, 552, 'Francisco', 'Ruiz Figueroa', 'francisco.ruiz.0552@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (47, 553, 'Andrea', 'Moreno Gómez', 'andrea.moreno.0553@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (47, 554, 'Guadalupe', 'Figueroa Reyes', 'guadalupe.figueroa.0554@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (47, 555, 'Rosa', 'Gómez Díaz', 'rosa.gomez.0555@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (47, 556, 'Elena', 'Ríos Aguilar', 'elena.rios.0556@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (47, 557, 'Norma', 'García Castillo', 'norma.garcia.0557@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (47, 558, 'Manuel', 'Díaz Guzmán', 'manuel.diaz.0558@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (47, 559, 'Adriana', 'Ibarra Luna', 'adriana.ibarra.0559@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (47, 560, 'Ana', 'Rodríguez Campos', 'ana.rodriguez.0560@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (47, 561, 'Carlos', 'Castillo Salinas', 'carlos.castillo.0561@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (47, 562, 'Ximena', 'Ramos Cortés', 'ximena.ramos.0562@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (47, 563, 'Ricardo', 'Morales Domínguez', 'ricardo.morales.0563@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (47, 564, 'Luis', 'Luna Medina', 'luis.luna.0564@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (48, 565, 'Claudia', 'Navarro Torres', 'claudia.navarro.0565@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (48, 566, 'Silvia', 'Pérez Mendoza', 'silvia.perez.0566@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (48, 567, 'Alejandra', 'Moreno Moreno', 'alejandra.moreno.0567@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (48, 568, 'Regina', 'Figueroa Álvarez', 'regina.figueroa.0568@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (48, 569, 'Sofía', 'Gómez Ríos', 'sofia.gomez.0569@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (48, 570, 'Miguel', 'Ríos Rojas', 'miguel.rios.0570@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (48, 571, 'Teresa', 'García Ibarra', 'teresa.garcia.0571@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (48, 572, 'Valeria', 'Díaz Delgado', 'valeria.diaz.0572@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (48, 573, 'Fernando', 'Ibarra Ramos', 'fernando.ibarra.0573@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (48, 574, 'Beatriz', 'Rodríguez Santos', 'beatriz.rodriguez.0574@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (48, 575, 'Manuel', 'Castillo Hernández', 'manuel.castillo.0575@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (48, 576, 'Raúl', 'Ramos González', 'raul.ramos.0576@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (49, 577, 'Isabel', 'Medina Ortiz', 'isabel.medina.0577@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (49, 578, 'Patricia', 'Torres Romero', 'patricia.torres.0578@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (49, 579, 'Verónica', 'Navarro Salazar', 'veronica.navarro.0579@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (49, 580, 'Yolanda', 'Pérez Vega', 'yolanda.perez.0580@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (49, 581, 'Gabriela', 'Moreno Navarro', 'gabriela.moreno.0581@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (49, 582, 'Sergio', 'Figueroa Cervantes', 'sergio.figueroa.0582@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (49, 583, 'María', 'Gómez Figueroa', 'maria.gomez.0583@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (49, 584, 'Andrea', 'Ríos Carrillo', 'andrea.rios.0584@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (49, 585, 'Francisco', 'García García', 'francisco.garcia.0585@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (49, 586, 'Rosa', 'Díaz López', 'rosa.diaz.0586@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (49, 587, 'Miguel', 'Ibarra Rodríguez', 'miguel.ibarra.0587@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (49, 588, 'Juan', 'Rodríguez Cruz', 'juan.rodriguez.0588@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (50, 589, 'Ana', 'Flores Guzmán', 'ana.flores.0589@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (50, 590, 'Paola', 'Salazar Luna', 'paola.salazar.0590@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (50, 591, 'Ximena', 'Medina Campos', 'ximena.medina.0591@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (50, 592, 'Carmen', 'Torres Salinas', 'carmen.torres.0592@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (50, 593, 'Laura', 'Navarro Cortés', 'laura.navarro.0593@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (50, 594, 'Carlos', 'Pérez Domínguez', 'carlos.perez.0594@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (50, 595, 'Daniela', 'Moreno Medina', 'daniela.moreno.0595@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (50, 596, 'Claudia', 'Figueroa Martínez', 'claudia.figueroa.0596@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (50, 597, 'Luis', 'Gómez Pérez', 'luis.gomez.0597@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (50, 598, 'Alejandra', 'Ríos Ramírez', 'alejandra.rios.0598@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (50, 599, 'Sergio', 'García Gómez', 'sergio.garcia.0599@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (50, 600, 'Roberto', 'Díaz Reyes', 'roberto.diaz.0600@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (51, 601, 'Valeria', 'Ortiz Rojas', 'valeria.ortiz.0601@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (51, 602, 'Mónica', 'Cortés Ibarra', 'monica.cortes.0602@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (51, 603, 'Beatriz', 'Flores Delgado', 'beatriz.flores.0603@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (51, 604, 'Mariana', 'Salazar Ramos', 'mariana.salazar.0604@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (51, 605, 'Jimena', 'Medina Santos', 'jimena.medina.0605@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (51, 606, 'Fernando', 'Torres Hernández', 'fernando.torres.0606@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (51, 607, 'Karla', 'Navarro González', 'karla.navarro.0607@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (51, 608, 'Isabel', 'Pérez Sánchez', 'isabel.perez.0608@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (51, 609, 'Raúl', 'Moreno Flores', 'raul.moreno.0609@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (51, 610, 'Verónica', 'Figueroa Vázquez', 'veronica.figueroa.0610@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (51, 611, 'Carlos', 'Gómez Torres', 'carlos.gomez.0611@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (51, 612, 'Eduardo', 'Ríos Mendoza', 'eduardo.rios.0612@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (52, 613, 'Andrea', 'Campos Cervantes', 'andrea.campos.0613@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (52, 614, 'Guadalupe', 'González Figueroa', 'guadalupe.gonzalez.0614@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (52, 615, 'Rosa', 'Ortiz Carrillo', 'rosa.ortiz.0615@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (52, 616, 'Elena', 'Cortés García', 'elena.cortes.0616@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (52, 617, 'Norma', 'Flores López', 'norma.flores.0617@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (52, 618, 'Francisco', 'Salazar Rodríguez', 'francisco.salazar.0618@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (52, 619, 'Adriana', 'Medina Cruz', 'adriana.medina.0619@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (52, 620, 'Ana', 'Torres Morales', 'ana.torres.0620@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (52, 621, 'Juan', 'Navarro Jiménez', 'juan.navarro.0621@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (52, 622, 'Ximena', 'Pérez Ruiz', 'ximena.perez.0622@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (52, 623, 'Fernando', 'Moreno Ortiz', 'fernando.moreno.0623@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (52, 624, 'Jorge', 'Figueroa Romero', 'jorge.figueroa.0624@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (53, 625, 'Claudia', 'Santos Domínguez', 'claudia.santos.0625@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (53, 626, 'Silvia', 'Jiménez Medina', 'silvia.jimenez.0626@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (53, 627, 'Alejandra', 'Campos Martínez', 'alejandra.campos.0627@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (53, 628, 'Regina', 'González Pérez', 'regina.gonzalez.0628@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (53, 629, 'Sofía', 'Ortiz Ramírez', 'sofia.ortiz.0629@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (53, 630, 'Luis', 'Cortés Gómez', 'luis.cortes.0630@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (53, 631, 'Teresa', 'Flores Reyes', 'teresa.flores.0631@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (53, 632, 'Valeria', 'Salazar Díaz', 'valeria.salazar.0632@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (53, 633, 'Roberto', 'Medina Aguilar', 'roberto.medina.0633@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (53, 634, 'Beatriz', 'Torres Castillo', 'beatriz.torres.0634@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (53, 635, 'Francisco', 'Navarro Guzmán', 'francisco.navarro.0635@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (53, 636, 'Héctor', 'Pérez Luna', 'hector.perez.0636@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (54, 637, 'Isabel', 'Cruz Hernández', 'isabel.cruz.0637@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (54, 638, 'Patricia', 'Guzmán González', 'patricia.guzman.0638@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (54, 639, 'Verónica', 'Santos Sánchez', 'veronica.santos.0639@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (54, 640, 'Yolanda', 'Jiménez Flores', 'yolanda.jimenez.0640@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (54, 641, 'Gabriela', 'Campos Vázquez', 'gabriela.campos.0641@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (54, 642, 'Raúl', 'González Torres', 'raul.gonzalez.0642@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (54, 643, 'María', 'Ortiz Mendoza', 'maria.ortiz.0643@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (54, 644, 'Andrea', 'Cortés Moreno', 'andrea.cortes.0644@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (54, 645, 'Eduardo', 'Flores Álvarez', 'eduardo.flores.0645@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (54, 646, 'Rosa', 'Salazar Ríos', 'rosa.salazar.0646@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (54, 647, 'Luis', 'Medina Rojas', 'luis.medina.0647@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (54, 648, 'Alberto', 'Torres Ibarra', 'alberto.torres.0648@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (55, 649, 'Ana', 'Aguilar Rodríguez', 'ana.aguilar.0649@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (55, 650, 'Paola', 'Delgado Cruz', 'paola.delgado.0650@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (55, 651, 'Ximena', 'Cruz Morales', 'ximena.cruz.0651@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (55, 652, 'Carmen', 'Guzmán Jiménez', 'carmen.guzman.0652@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (55, 653, 'Laura', 'Santos Ruiz', 'laura.santos.0653@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (55, 654, 'Juan', 'Jiménez Ortiz', 'juan.jimenez.0654@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (55, 655, 'Daniela', 'Campos Romero', 'daniela.campos.0655@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (55, 656, 'Claudia', 'González Salazar', 'claudia.gonzalez.0656@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (55, 657, 'Jorge', 'Ortiz Vega', 'jorge.ortiz.0657@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (55, 658, 'Alejandra', 'Cortés Navarro', 'alejandra.cortes.0658@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (55, 659, 'Raúl', 'Flores Cervantes', 'raul.flores.0659@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (55, 660, 'José', 'Salazar Figueroa', 'jose.salazar.0660@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (56, 661, 'Valeria', 'Rojas Gómez', 'valeria.rojas.0661@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (56, 662, 'Mónica', 'López Reyes', 'monica.lopez.0662@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (56, 663, 'Beatriz', 'Aguilar Díaz', 'beatriz.aguilar.0663@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (56, 664, 'Mariana', 'Delgado Aguilar', 'mariana.delgado.0664@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (56, 665, 'Jimena', 'Cruz Castillo', 'jimena.cruz.0665@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (56, 666, 'Roberto', 'Guzmán Guzmán', 'roberto.guzman.0666@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (56, 667, 'Karla', 'Santos Luna', 'karla.santos.0667@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (56, 668, 'Isabel', 'Jiménez Campos', 'isabel.jimenez.0668@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (56, 669, 'Héctor', 'Campos Salinas', 'hector.campos.0669@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (56, 670, 'Verónica', 'González Cortés', 'veronica.gonzalez.0670@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (56, 671, 'Juan', 'Ortiz Domínguez', 'juan.ortiz.0671@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (56, 672, 'Arturo', 'Cortés Medina', 'arturo.cortes.0672@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (57, 673, 'Andrea', 'Carrillo Torres', 'andrea.carrillo.0673@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (57, 674, 'Guadalupe', 'Reyes Mendoza', 'guadalupe.reyes.0674@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (57, 675, 'Rosa', 'Rojas Moreno', 'rosa.rojas.0675@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (57, 676, 'Elena', 'López Álvarez', 'elena.lopez.0676@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (57, 677, 'Norma', 'Aguilar Ríos', 'norma.aguilar.0677@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (57, 678, 'Eduardo', 'Delgado Rojas', 'eduardo.delgado.0678@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (57, 679, 'Adriana', 'Cruz Ibarra', 'adriana.cruz.0679@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (57, 680, 'Ana', 'Guzmán Delgado', 'ana.guzman.0680@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (57, 681, 'Alberto', 'Santos Ramos', 'alberto.santos.0681@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (57, 682, 'Ximena', 'Jiménez Santos', 'ximena.jimenez.0682@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (57, 683, 'Roberto', 'Campos Hernández', 'roberto.campos.0683@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (57, 684, 'Diego', 'González González', 'diego.gonzalez.0684@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (58, 685, 'Claudia', 'Ramírez Ortiz', 'claudia.ramirez.0685@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (58, 686, 'Silvia', 'Álvarez Romero', 'silvia.alvarez.0686@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (58, 687, 'Alejandra', 'Carrillo Salazar', 'alejandra.carrillo.0687@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (58, 688, 'Regina', 'Reyes Vega', 'regina.reyes.0688@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (58, 689, 'Sofía', 'Rojas Navarro', 'sofia.rojas.0689@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (58, 690, 'Jorge', 'López Cervantes', 'jorge.lopez.0690@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (58, 691, 'Teresa', 'Aguilar Figueroa', 'teresa.aguilar.0691@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (58, 692, 'Valeria', 'Delgado Carrillo', 'valeria.delgado.0692@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (58, 693, 'José', 'Cruz García', 'jose.cruz.0693@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (58, 694, 'Beatriz', 'Guzmán López', 'beatriz.guzman.0694@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (58, 695, 'Eduardo', 'Santos Rodríguez', 'eduardo.santos.0695@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (58, 696, 'Ricardo', 'Jiménez Cruz', 'ricardo.jimenez.0696@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (59, 697, 'Isabel', 'Mendoza Guzmán', 'isabel.mendoza.0697@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (59, 698, 'Patricia', 'Cervantes Luna', 'patricia.cervantes.0698@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (59, 699, 'Verónica', 'Ramírez Campos', 'veronica.ramirez.0699@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (59, 700, 'Yolanda', 'Álvarez Salinas', 'yolanda.alvarez.0700@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (59, 701, 'Gabriela', 'Carrillo Cortés', 'gabriela.carrillo.0701@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (59, 702, 'Héctor', 'Reyes Domínguez', 'hector.reyes.0702@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (59, 703, 'María', 'Rojas Medina', 'maria.rojas.0703@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (59, 704, 'Andrea', 'López Martínez', 'andrea.lopez.0704@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (59, 705, 'Arturo', 'Aguilar Pérez', 'arturo.aguilar.0705@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (59, 706, 'Rosa', 'Delgado Ramírez', 'rosa.delgado.0706@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (59, 707, 'Jorge', 'Cruz Gómez', 'jorge.cruz.0707@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (59, 708, 'Manuel', 'Guzmán Reyes', 'manuel.guzman.0708@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (60, 709, 'Ana', 'Vega Rojas', 'ana.vega.0709@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (60, 710, 'Paola', 'Martínez Ibarra', 'paola.martinez.0710@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (60, 711, 'Ximena', 'Mendoza Delgado', 'ximena.mendoza.0711@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (60, 712, 'Carmen', 'Cervantes Ramos', 'carmen.cervantes.0712@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (60, 713, 'Laura', 'Ramírez Santos', 'laura.ramirez.0713@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (60, 714, 'Alberto', 'Álvarez Hernández', 'alberto.alvarez.0714@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (60, 715, 'Daniela', 'Carrillo González', 'daniela.carrillo.0715@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (60, 716, 'Claudia', 'Reyes Sánchez', 'claudia.reyes.0716@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (60, 717, 'Diego', 'Rojas Flores', 'diego.rojas.0717@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (60, 718, 'Alejandra', 'López Vázquez', 'alejandra.lopez.0718@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (60, 719, 'Héctor', 'Aguilar Torres', 'hector.aguilar.0719@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (60, 720, 'Miguel', 'Delgado Mendoza', 'miguel.delgado.0720@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (61, 721, 'Valeria', 'Domínguez Cervantes', 'valeria.dominguez.0721@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (61, 722, 'Mónica', 'Vázquez Figueroa', 'monica.vazquez.0722@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (61, 723, 'Beatriz', 'Vega Carrillo', 'beatriz.vega.0723@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (61, 724, 'Mariana', 'Martínez García', 'mariana.martinez.0724@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (61, 725, 'Jimena', 'Mendoza López', 'jimena.mendoza.0725@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (61, 726, 'José', 'Cervantes Rodríguez', 'jose.cervantes.0726@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (61, 727, 'Karla', 'Ramírez Cruz', 'karla.ramirez.0727@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (61, 728, 'Isabel', 'Álvarez Morales', 'isabel.alvarez.0728@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (61, 729, 'Ricardo', 'Carrillo Jiménez', 'ricardo.carrillo.0729@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (61, 730, 'Verónica', 'Reyes Ruiz', 'veronica.reyes.0730@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (61, 731, 'Alberto', 'Rojas Ortiz', 'alberto.rojas.0731@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (61, 732, 'Sergio', 'López Romero', 'sergio.lopez.0732@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (62, 733, 'Andrea', 'Sánchez Domínguez', 'andrea.sanchez.0733@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (62, 734, 'Guadalupe', 'Romero Medina', 'guadalupe.romero.0734@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (62, 735, 'Rosa', 'Domínguez Martínez', 'rosa.dominguez.0735@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (62, 736, 'Elena', 'Vázquez Pérez', 'elena.vazquez.0736@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (62, 737, 'Norma', 'Vega Ramírez', 'norma.vega.0737@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (62, 738, 'Arturo', 'Martínez Gómez', 'arturo.martinez.0738@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (62, 739, 'Adriana', 'Mendoza Reyes', 'adriana.mendoza.0739@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (62, 740, 'Ana', 'Cervantes Díaz', 'ana.cervantes.0740@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (62, 741, 'Manuel', 'Ramírez Aguilar', 'manuel.ramirez.0741@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (62, 742, 'Ximena', 'Álvarez Castillo', 'ximena.alvarez.0742@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (62, 743, 'José', 'Carrillo Guzmán', 'jose.carrillo.0743@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (62, 744, 'Carlos', 'Reyes Luna', 'carlos.reyes.0744@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (63, 745, 'Claudia', 'Ruiz Hernández', 'claudia.ruiz.0745@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (63, 746, 'Silvia', 'Salinas González', 'silvia.salinas.0746@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (63, 747, 'Alejandra', 'Sánchez Sánchez', 'alejandra.sanchez.0747@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (63, 748, 'Regina', 'Romero Flores', 'regina.romero.0748@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (63, 749, 'Sofía', 'Domínguez Vázquez', 'sofia.dominguez.0749@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (63, 750, 'Diego', 'Vázquez Torres', 'diego.vazquez.0750@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (63, 751, 'Teresa', 'Vega Mendoza', 'teresa.vega.0751@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (63, 752, 'Valeria', 'Martínez Moreno', 'valeria.martinez.0752@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (63, 753, 'Miguel', 'Mendoza Álvarez', 'miguel.mendoza.0753@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (63, 754, 'Beatriz', 'Cervantes Ríos', 'beatriz.cervantes.0754@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (63, 755, 'Arturo', 'Ramírez Rojas', 'arturo.ramirez.0755@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (63, 756, 'Fernando', 'Álvarez Ibarra', 'fernando.alvarez.0756@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (64, 757, 'Isabel', 'Luna Rodríguez', 'isabel.luna.0757@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (64, 758, 'Patricia', 'Hernández Cruz', 'patricia.hernandez.0758@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (64, 759, 'Verónica', 'Ruiz Morales', 'veronica.ruiz.0759@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (64, 760, 'Yolanda', 'Salinas Jiménez', 'yolanda.salinas.0760@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (64, 761, 'Gabriela', 'Sánchez Ruiz', 'gabriela.sanchez.0761@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (64, 762, 'Ricardo', 'Romero Ortiz', 'ricardo.romero.0762@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (64, 763, 'María', 'Domínguez Romero', 'maria.dominguez.0763@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (64, 764, 'Andrea', 'Vázquez Salazar', 'andrea.vazquez.0764@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (64, 765, 'Sergio', 'Vega Vega', 'sergio.vega.0765@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (64, 766, 'Rosa', 'Martínez Navarro', 'rosa.martinez.0766@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (64, 767, 'Diego', 'Mendoza Cervantes', 'diego.mendoza.0767@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (64, 768, 'Francisco', 'Cervantes Figueroa', 'francisco.cervantes.0768@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (65, 769, 'Ana', 'Ramos Gómez', 'ana.ramos.0769@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (65, 770, 'Paola', 'Morales Reyes', 'paola.morales.0770@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (65, 771, 'Ximena', 'Luna Díaz', 'ximena.luna.0771@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (65, 772, 'Carmen', 'Hernández Aguilar', 'carmen.hernandez.0772@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (65, 773, 'Laura', 'Ruiz Castillo', 'laura.ruiz.0773@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (65, 774, 'Manuel', 'Salinas Guzmán', 'manuel.salinas.0774@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (65, 775, 'Daniela', 'Sánchez Luna', 'daniela.sanchez.0775@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (65, 776, 'Claudia', 'Romero Campos', 'claudia.romero.0776@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (65, 777, 'Carlos', 'Domínguez Salinas', 'carlos.dominguez.0777@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (65, 778, 'Alejandra', 'Vázquez Cortés', 'alejandra.vazquez.0778@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (65, 779, 'Ricardo', 'Vega Domínguez', 'ricardo.vega.0779@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (65, 780, 'Luis', 'Martínez Medina', 'luis.martinez.0780@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (66, 781, 'Valeria', 'Rodríguez Torres', 'valeria.rodriguez.0781@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (66, 782, 'Mónica', 'Castillo Mendoza', 'monica.castillo.0782@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (66, 783, 'Beatriz', 'Ramos Moreno', 'beatriz.ramos.0783@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (66, 784, 'Mariana', 'Morales Álvarez', 'mariana.morales.0784@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (66, 785, 'Jimena', 'Luna Ríos', 'jimena.luna.0785@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (66, 786, 'Miguel', 'Hernández Rojas', 'miguel.hernandez.0786@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (66, 787, 'Karla', 'Ruiz Ibarra', 'karla.ruiz.0787@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (66, 788, 'Isabel', 'Salinas Delgado', 'isabel.salinas.0788@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (66, 789, 'Fernando', 'Sánchez Ramos', 'fernando.sanchez.0789@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (66, 790, 'Verónica', 'Romero Santos', 'veronica.romero.0790@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (66, 791, 'Manuel', 'Domínguez Hernández', 'manuel.dominguez.0791@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (66, 792, 'Raúl', 'Vázquez González', 'raul.vazquez.0792@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (67, 793, 'Andrea', 'Díaz Ortiz', 'andrea.diaz.0793@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (67, 794, 'Guadalupe', 'Ibarra Romero', 'guadalupe.ibarra.0794@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (67, 795, 'Rosa', 'Rodríguez Salazar', 'rosa.rodriguez.0795@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (67, 796, 'Elena', 'Castillo Vega', 'elena.castillo.0796@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (67, 797, 'Norma', 'Ramos Navarro', 'norma.ramos.0797@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (67, 798, 'Sergio', 'Morales Cervantes', 'sergio.morales.0798@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (67, 799, 'Adriana', 'Luna Figueroa', 'adriana.luna.0799@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (67, 800, 'Ana', 'Hernández Carrillo', 'ana.hernandez.0800@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (67, 801, 'Francisco', 'Ruiz García', 'francisco.ruiz.0801@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (67, 802, 'Ximena', 'Salinas López', 'ximena.salinas.0802@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (67, 803, 'Miguel', 'Sánchez Rodríguez', 'miguel.sanchez.0803@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (67, 804, 'Juan', 'Romero Cruz', 'juan.romero.0804@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (68, 805, 'Claudia', 'Ríos Guzmán', 'claudia.rios.0805@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (68, 806, 'Silvia', 'García Luna', 'silvia.garcia.0806@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (68, 807, 'Alejandra', 'Díaz Campos', 'alejandra.diaz.0807@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (68, 808, 'Regina', 'Ibarra Salinas', 'regina.ibarra.0808@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (68, 809, 'Sofía', 'Rodríguez Cortés', 'sofia.rodriguez.0809@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (68, 810, 'Carlos', 'Castillo Domínguez', 'carlos.castillo.0810@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (68, 811, 'Teresa', 'Ramos Medina', 'teresa.ramos.0811@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (68, 812, 'Valeria', 'Morales Martínez', 'valeria.morales.0812@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (68, 813, 'Luis', 'Luna Pérez', 'luis.luna.0813@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (68, 814, 'Beatriz', 'Hernández Ramírez', 'beatriz.hernandez.0814@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (68, 815, 'Sergio', 'Ruiz Gómez', 'sergio.ruiz.0815@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (68, 816, 'Roberto', 'Salinas Reyes', 'roberto.salinas.0816@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (69, 817, 'Isabel', 'Figueroa Rojas', 'isabel.figueroa.0817@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (69, 818, 'Patricia', 'Gómez Ibarra', 'patricia.gomez.0818@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (69, 819, 'Verónica', 'Ríos Delgado', 'veronica.rios.0819@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (69, 820, 'Yolanda', 'García Ramos', 'yolanda.garcia.0820@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (69, 821, 'Gabriela', 'Díaz Santos', 'gabriela.diaz.0821@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (69, 822, 'Fernando', 'Ibarra Hernández', 'fernando.ibarra.0822@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (69, 823, 'María', 'Rodríguez González', 'maria.rodriguez.0823@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (69, 824, 'Andrea', 'Castillo Sánchez', 'andrea.castillo.0824@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (69, 825, 'Raúl', 'Ramos Flores', 'raul.ramos.0825@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (69, 826, 'Rosa', 'Morales Vázquez', 'rosa.morales.0826@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (69, 827, 'Carlos', 'Luna Torres', 'carlos.luna.0827@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (69, 828, 'Eduardo', 'Hernández Mendoza', 'eduardo.hernandez.0828@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (70, 829, 'Ana', 'Pérez Cervantes', 'ana.perez.0829@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (70, 830, 'Paola', 'Moreno Figueroa', 'paola.moreno.0830@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (70, 831, 'Ximena', 'Figueroa Carrillo', 'ximena.figueroa.0831@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (70, 832, 'Carmen', 'Gómez García', 'carmen.gomez.0832@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (70, 833, 'Laura', 'Ríos López', 'laura.rios.0833@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (70, 834, 'Francisco', 'García Rodríguez', 'francisco.garcia.0834@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (70, 835, 'Daniela', 'Díaz Cruz', 'daniela.diaz.0835@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (70, 836, 'Claudia', 'Ibarra Morales', 'claudia.ibarra.0836@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (70, 837, 'Juan', 'Rodríguez Jiménez', 'juan.rodriguez.0837@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (70, 838, 'Alejandra', 'Castillo Ruiz', 'alejandra.castillo.0838@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (70, 839, 'Fernando', 'Ramos Ortiz', 'fernando.ramos.0839@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (70, 840, 'Jorge', 'Morales Romero', 'jorge.morales.0840@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (71, 841, 'Valeria', 'Torres Domínguez', 'valeria.torres.0841@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (71, 842, 'Mónica', 'Navarro Medina', 'monica.navarro.0842@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (71, 843, 'Beatriz', 'Pérez Martínez', 'beatriz.perez.0843@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (71, 844, 'Mariana', 'Moreno Pérez', 'mariana.moreno.0844@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (71, 845, 'Jimena', 'Figueroa Ramírez', 'jimena.figueroa.0845@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (71, 846, 'Luis', 'Gómez Gómez', 'luis.gomez.0846@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (71, 847, 'Karla', 'Ríos Reyes', 'karla.rios.0847@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (71, 848, 'Isabel', 'García Díaz', 'isabel.garcia.0848@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (71, 849, 'Roberto', 'Díaz Aguilar', 'roberto.diaz.0849@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (71, 850, 'Verónica', 'Ibarra Castillo', 'veronica.ibarra.0850@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (71, 851, 'Francisco', 'Rodríguez Guzmán', 'francisco.rodriguez.0851@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (71, 852, 'Héctor', 'Castillo Luna', 'hector.castillo.0852@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (72, 853, 'Andrea', 'Salazar Hernández', 'andrea.salazar.0853@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (72, 854, 'Guadalupe', 'Medina González', 'guadalupe.medina.0854@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (72, 855, 'Rosa', 'Torres Sánchez', 'rosa.torres.0855@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (72, 856, 'Elena', 'Navarro Flores', 'elena.navarro.0856@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (72, 857, 'Norma', 'Pérez Vázquez', 'norma.perez.0857@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (72, 858, 'Raúl', 'Moreno Torres', 'raul.moreno.0858@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (72, 859, 'Adriana', 'Figueroa Mendoza', 'adriana.figueroa.0859@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (72, 860, 'Ana', 'Gómez Moreno', 'ana.gomez.0860@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (72, 861, 'Eduardo', 'Ríos Álvarez', 'eduardo.rios.0861@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (72, 862, 'Ximena', 'García Ríos', 'ximena.garcia.0862@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (72, 863, 'Luis', 'Díaz Rojas', 'luis.diaz.0863@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (72, 864, 'Alberto', 'Ibarra Ibarra', 'alberto.ibarra.0864@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (73, 865, 'Claudia', 'Cortés Rodríguez', 'claudia.cortes.0865@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (73, 866, 'Silvia', 'Flores Cruz', 'silvia.flores.0866@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (73, 867, 'Alejandra', 'Salazar Morales', 'alejandra.salazar.0867@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (73, 868, 'Regina', 'Medina Jiménez', 'regina.medina.0868@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (73, 869, 'Sofía', 'Torres Ruiz', 'sofia.torres.0869@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (73, 870, 'Juan', 'Navarro Ortiz', 'juan.navarro.0870@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (73, 871, 'Teresa', 'Pérez Romero', 'teresa.perez.0871@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (73, 872, 'Valeria', 'Moreno Salazar', 'valeria.moreno.0872@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (73, 873, 'Jorge', 'Figueroa Vega', 'jorge.figueroa.0873@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (73, 874, 'Beatriz', 'Gómez Navarro', 'beatriz.gomez.0874@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (73, 875, 'Raúl', 'Ríos Cervantes', 'raul.rios.0875@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (73, 876, 'José', 'García Figueroa', 'jose.garcia.0876@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (74, 877, 'Isabel', 'González Gómez', 'isabel.gonzalez.0877@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (74, 878, 'Patricia', 'Ortiz Reyes', 'patricia.ortiz.0878@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (74, 879, 'Verónica', 'Cortés Díaz', 'veronica.cortes.0879@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (74, 880, 'Yolanda', 'Flores Aguilar', 'yolanda.flores.0880@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (74, 881, 'Gabriela', 'Salazar Castillo', 'gabriela.salazar.0881@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (74, 882, 'Roberto', 'Medina Guzmán', 'roberto.medina.0882@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (74, 883, 'María', 'Torres Luna', 'maria.torres.0883@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (74, 884, 'Andrea', 'Navarro Campos', 'andrea.navarro.0884@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (74, 885, 'Héctor', 'Pérez Salinas', 'hector.perez.0885@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (74, 886, 'Rosa', 'Moreno Cortés', 'rosa.moreno.0886@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (74, 887, 'Juan', 'Figueroa Domínguez', 'juan.figueroa.0887@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (74, 888, 'Arturo', 'Gómez Medina', 'arturo.gomez.0888@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (75, 889, 'Ana', 'Jiménez Torres', 'ana.jimenez.0889@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (75, 890, 'Paola', 'Campos Mendoza', 'paola.campos.0890@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (75, 891, 'Ximena', 'González Moreno', 'ximena.gonzalez.0891@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (75, 892, 'Carmen', 'Ortiz Álvarez', 'carmen.ortiz.0892@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (75, 893, 'Laura', 'Cortés Ríos', 'laura.cortes.0893@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (75, 894, 'Eduardo', 'Flores Rojas', 'eduardo.flores.0894@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (75, 895, 'Daniela', 'Salazar Ibarra', 'daniela.salazar.0895@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (75, 896, 'Claudia', 'Medina Delgado', 'claudia.medina.0896@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (75, 897, 'Alberto', 'Torres Ramos', 'alberto.torres.0897@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (75, 898, 'Alejandra', 'Navarro Santos', 'alejandra.navarro.0898@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (75, 899, 'Roberto', 'Pérez Hernández', 'roberto.perez.0899@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (75, 900, 'Diego', 'Moreno González', 'diego.moreno.0900@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (76, 901, 'Valeria', 'Guzmán Ortiz', 'valeria.guzman.0901@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (76, 902, 'Mónica', 'Santos Romero', 'monica.santos.0902@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (76, 903, 'Beatriz', 'Jiménez Salazar', 'beatriz.jimenez.0903@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (76, 904, 'Mariana', 'Campos Vega', 'mariana.campos.0904@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (76, 905, 'Jimena', 'González Navarro', 'jimena.gonzalez.0905@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (76, 906, 'Jorge', 'Ortiz Cervantes', 'jorge.ortiz.0906@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (76, 907, 'Karla', 'Cortés Figueroa', 'karla.cortes.0907@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (76, 908, 'Isabel', 'Flores Carrillo', 'isabel.flores.0908@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (76, 909, 'José', 'Salazar García', 'jose.salazar.0909@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (76, 910, 'Verónica', 'Medina López', 'veronica.medina.0910@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (76, 911, 'Eduardo', 'Torres Rodríguez', 'eduardo.torres.0911@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (76, 912, 'Ricardo', 'Navarro Cruz', 'ricardo.navarro.0912@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (77, 913, 'Andrea', 'Delgado Guzmán', 'andrea.delgado.0913@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (77, 914, 'Guadalupe', 'Cruz Luna', 'guadalupe.cruz.0914@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (77, 915, 'Rosa', 'Guzmán Campos', 'rosa.guzman.0915@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (77, 916, 'Elena', 'Santos Salinas', 'elena.santos.0916@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (77, 917, 'Norma', 'Jiménez Cortés', 'norma.jimenez.0917@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (77, 918, 'Héctor', 'Campos Domínguez', 'hector.campos.0918@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (77, 919, 'Adriana', 'González Medina', 'adriana.gonzalez.0919@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (77, 920, 'Ana', 'Ortiz Martínez', 'ana.ortiz.0920@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (77, 921, 'Arturo', 'Cortés Pérez', 'arturo.cortes.0921@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (77, 922, 'Ximena', 'Flores Ramírez', 'ximena.flores.0922@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (77, 923, 'Jorge', 'Salazar Gómez', 'jorge.salazar.0923@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (77, 924, 'Manuel', 'Medina Reyes', 'manuel.medina.0924@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (78, 925, 'Claudia', 'López Rojas', 'claudia.lopez.0925@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (78, 926, 'Silvia', 'Aguilar Ibarra', 'silvia.aguilar.0926@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (78, 927, 'Alejandra', 'Delgado Delgado', 'alejandra.delgado.0927@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (78, 928, 'Regina', 'Cruz Ramos', 'regina.cruz.0928@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (78, 929, 'Sofía', 'Guzmán Santos', 'sofia.guzman.0929@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (78, 930, 'Alberto', 'Santos Hernández', 'alberto.santos.0930@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (78, 931, 'Teresa', 'Jiménez González', 'teresa.jimenez.0931@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (78, 932, 'Valeria', 'Campos Sánchez', 'valeria.campos.0932@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (78, 933, 'Diego', 'González Flores', 'diego.gonzalez.0933@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (78, 934, 'Beatriz', 'Ortiz Vázquez', 'beatriz.ortiz.0934@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (78, 935, 'Héctor', 'Cortés Torres', 'hector.cortes.0935@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (78, 936, 'Miguel', 'Flores Mendoza', 'miguel.flores.0936@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (79, 937, 'Isabel', 'Reyes Cervantes', 'isabel.reyes.0937@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (79, 938, 'Patricia', 'Rojas Figueroa', 'patricia.rojas.0938@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (79, 939, 'Verónica', 'López Carrillo', 'veronica.lopez.0939@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (79, 940, 'Yolanda', 'Aguilar García', 'yolanda.aguilar.0940@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (79, 941, 'Gabriela', 'Delgado López', 'gabriela.delgado.0941@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (79, 942, 'José', 'Cruz Rodríguez', 'jose.cruz.0942@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (79, 943, 'María', 'Guzmán Cruz', 'maria.guzman.0943@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (79, 944, 'Andrea', 'Santos Morales', 'andrea.santos.0944@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (79, 945, 'Ricardo', 'Jiménez Jiménez', 'ricardo.jimenez.0945@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (79, 946, 'Rosa', 'Campos Ruiz', 'rosa.campos.0946@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (79, 947, 'Alberto', 'González Ortiz', 'alberto.gonzalez.0947@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (79, 948, 'Sergio', 'Ortiz Romero', 'sergio.ortiz.0948@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (80, 949, 'Ana', 'Álvarez Domínguez', 'ana.alvarez.0949@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (80, 950, 'Paola', 'Carrillo Medina', 'paola.carrillo.0950@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (80, 951, 'Ximena', 'Reyes Martínez', 'ximena.reyes.0951@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (80, 952, 'Carmen', 'Rojas Pérez', 'carmen.rojas.0952@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (80, 953, 'Laura', 'López Ramírez', 'laura.lopez.0953@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (80, 954, 'Arturo', 'Aguilar Gómez', 'arturo.aguilar.0954@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (80, 955, 'Daniela', 'Delgado Reyes', 'daniela.delgado.0955@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (80, 956, 'Claudia', 'Cruz Díaz', 'claudia.cruz.0956@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (80, 957, 'Manuel', 'Guzmán Aguilar', 'manuel.guzman.0957@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (80, 958, 'Alejandra', 'Santos Castillo', 'alejandra.santos.0958@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (80, 959, 'José', 'Jiménez Guzmán', 'jose.jimenez.0959@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (80, 960, 'Carlos', 'Campos Luna', 'carlos.campos.0960@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (81, 961, 'Valeria', 'Cervantes Hernández', 'valeria.cervantes.0961@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (81, 962, 'Mónica', 'Ramírez González', 'monica.ramirez.0962@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (81, 963, 'Beatriz', 'Álvarez Sánchez', 'beatriz.alvarez.0963@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (81, 964, 'Mariana', 'Carrillo Flores', 'mariana.carrillo.0964@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (81, 965, 'Jimena', 'Reyes Vázquez', 'jimena.reyes.0965@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (81, 966, 'Diego', 'Rojas Torres', 'diego.rojas.0966@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (81, 967, 'Karla', 'López Mendoza', 'karla.lopez.0967@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (81, 968, 'Isabel', 'Aguilar Moreno', 'isabel.aguilar.0968@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (81, 969, 'Miguel', 'Delgado Álvarez', 'miguel.delgado.0969@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (81, 970, 'Verónica', 'Cruz Ríos', 'veronica.cruz.0970@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (81, 971, 'Arturo', 'Guzmán Rojas', 'arturo.guzman.0971@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (81, 972, 'Fernando', 'Santos Ibarra', 'fernando.santos.0972@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (82, 973, 'Andrea', 'Martínez Rodríguez', 'andrea.martinez.0973@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (82, 974, 'Guadalupe', 'Mendoza Cruz', 'guadalupe.mendoza.0974@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (82, 975, 'Rosa', 'Cervantes Morales', 'rosa.cervantes.0975@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (82, 976, 'Elena', 'Ramírez Jiménez', 'elena.ramirez.0976@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (82, 977, 'Norma', 'Álvarez Ruiz', 'norma.alvarez.0977@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (82, 978, 'Ricardo', 'Carrillo Ortiz', 'ricardo.carrillo.0978@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (82, 979, 'Adriana', 'Reyes Romero', 'adriana.reyes.0979@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (82, 980, 'Ana', 'Rojas Salazar', 'ana.rojas.0980@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (82, 981, 'Sergio', 'López Vega', 'sergio.lopez.0981@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (82, 982, 'Ximena', 'Aguilar Navarro', 'ximena.aguilar.0982@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (82, 983, 'Diego', 'Delgado Cervantes', 'diego.delgado.0983@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (82, 984, 'Francisco', 'Cruz Figueroa', 'francisco.cruz.0984@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (83, 985, 'Claudia', 'Vázquez Gómez', 'claudia.vazquez.0985@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (83, 986, 'Silvia', 'Vega Reyes', 'silvia.vega.0986@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (83, 987, 'Alejandra', 'Martínez Díaz', 'alejandra.martinez.0987@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (83, 988, 'Regina', 'Mendoza Aguilar', 'regina.mendoza.0988@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (83, 989, 'Sofía', 'Cervantes Castillo', 'sofia.cervantes.0989@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (83, 990, 'Manuel', 'Ramírez Guzmán', 'manuel.ramirez.0990@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (83, 991, 'Teresa', 'Álvarez Luna', 'teresa.alvarez.0991@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (83, 992, 'Valeria', 'Carrillo Campos', 'valeria.carrillo.0992@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (83, 993, 'Carlos', 'Reyes Salinas', 'carlos.reyes.0993@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (83, 994, 'Beatriz', 'Rojas Cortés', 'beatriz.rojas.0994@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (83, 995, 'Ricardo', 'López Domínguez', 'ricardo.lopez.0995@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (83, 996, 'Luis', 'Aguilar Medina', 'luis.aguilar.0996@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (84, 997, 'Isabel', 'Romero Torres', 'isabel.romero.0997@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (84, 998, 'Patricia', 'Domínguez Mendoza', 'patricia.dominguez.0998@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (84, 999, 'Verónica', 'Vázquez Moreno', 'veronica.vazquez.0999@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (84, 1000, 'Yolanda', 'Vega Álvarez', 'yolanda.vega.1000@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (84, 1001, 'Gabriela', 'Martínez Ríos', 'gabriela.martinez.1001@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (84, 1002, 'Miguel', 'Mendoza Rojas', 'miguel.mendoza.1002@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (84, 1003, 'María', 'Cervantes Ibarra', 'maria.cervantes.1003@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (84, 1004, 'Andrea', 'Ramírez Delgado', 'andrea.ramirez.1004@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (84, 1005, 'Fernando', 'Álvarez Ramos', 'fernando.alvarez.1005@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (84, 1006, 'Rosa', 'Carrillo Santos', 'rosa.carrillo.1006@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (84, 1007, 'Manuel', 'Reyes Hernández', 'manuel.reyes.1007@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (84, 1008, 'Raúl', 'Rojas González', 'raul.rojas.1008@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (85, 1009, 'Ana', 'Salinas Ortiz', 'ana.salinas.1009@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (85, 1010, 'Paola', 'Sánchez Romero', 'paola.sanchez.1010@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (85, 1011, 'Ximena', 'Romero Salazar', 'ximena.romero.1011@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (85, 1012, 'Carmen', 'Domínguez Vega', 'carmen.dominguez.1012@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (85, 1013, 'Laura', 'Vázquez Navarro', 'laura.vazquez.1013@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (85, 1014, 'Sergio', 'Vega Cervantes', 'sergio.vega.1014@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (85, 1015, 'Daniela', 'Martínez Figueroa', 'daniela.martinez.1015@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (85, 1016, 'Claudia', 'Mendoza Carrillo', 'claudia.mendoza.1016@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (85, 1017, 'Francisco', 'Cervantes García', 'francisco.cervantes.1017@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (85, 1018, 'Alejandra', 'Ramírez López', 'alejandra.ramirez.1018@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (85, 1019, 'Miguel', 'Álvarez Rodríguez', 'miguel.alvarez.1019@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (85, 1020, 'Juan', 'Carrillo Cruz', 'juan.carrillo.1020@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (86, 1021, 'Valeria', 'Hernández Guzmán', 'valeria.hernandez.1021@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (86, 1022, 'Mónica', 'Ruiz Luna', 'monica.ruiz.1022@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (86, 1023, 'Beatriz', 'Salinas Campos', 'beatriz.salinas.1023@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (86, 1024, 'Mariana', 'Sánchez Salinas', 'mariana.sanchez.1024@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (86, 1025, 'Jimena', 'Romero Cortés', 'jimena.romero.1025@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (86, 1026, 'Carlos', 'Domínguez Domínguez', 'carlos.dominguez.1026@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (86, 1027, 'Karla', 'Vázquez Medina', 'karla.vazquez.1027@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (86, 1028, 'Isabel', 'Vega Martínez', 'isabel.vega.1028@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (86, 1029, 'Luis', 'Martínez Pérez', 'luis.martinez.1029@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (86, 1030, 'Verónica', 'Mendoza Ramírez', 'veronica.mendoza.1030@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (86, 1031, 'Sergio', 'Cervantes Gómez', 'sergio.cervantes.1031@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (86, 1032, 'Roberto', 'Ramírez Reyes', 'roberto.ramirez.1032@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (87, 1033, 'Andrea', 'Morales Rojas', 'andrea.morales.1033@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (87, 1034, 'Guadalupe', 'Luna Ibarra', 'guadalupe.luna.1034@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (87, 1035, 'Rosa', 'Hernández Delgado', 'rosa.hernandez.1035@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (87, 1036, 'Elena', 'Ruiz Ramos', 'elena.ruiz.1036@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (87, 1037, 'Norma', 'Salinas Santos', 'norma.salinas.1037@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (87, 1038, 'Fernando', 'Sánchez Hernández', 'fernando.sanchez.1038@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (87, 1039, 'Adriana', 'Romero González', 'adriana.romero.1039@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (87, 1040, 'Ana', 'Domínguez Sánchez', 'ana.dominguez.1040@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (87, 1041, 'Raúl', 'Vázquez Flores', 'raul.vazquez.1041@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (87, 1042, 'Ximena', 'Vega Vázquez', 'ximena.vega.1042@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (87, 1043, 'Carlos', 'Martínez Torres', 'carlos.martinez.1043@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (87, 1044, 'Eduardo', 'Mendoza Mendoza', 'eduardo.mendoza.1044@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (88, 1045, 'Claudia', 'Castillo Cervantes', 'claudia.castillo.1045@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (88, 1046, 'Silvia', 'Ramos Figueroa', 'silvia.ramos.1046@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (88, 1047, 'Alejandra', 'Morales Carrillo', 'alejandra.morales.1047@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (88, 1048, 'Regina', 'Luna García', 'regina.luna.1048@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (88, 1049, 'Sofía', 'Hernández López', 'sofia.hernandez.1049@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (88, 1050, 'Francisco', 'Ruiz Rodríguez', 'francisco.ruiz.1050@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (88, 1051, 'Teresa', 'Salinas Cruz', 'teresa.salinas.1051@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (88, 1052, 'Valeria', 'Sánchez Morales', 'valeria.sanchez.1052@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (88, 1053, 'Juan', 'Romero Jiménez', 'juan.romero.1053@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (88, 1054, 'Beatriz', 'Domínguez Ruiz', 'beatriz.dominguez.1054@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (88, 1055, 'Fernando', 'Vázquez Ortiz', 'fernando.vazquez.1055@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (88, 1056, 'Jorge', 'Vega Romero', 'jorge.vega.1056@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (89, 1057, 'Isabel', 'Ibarra Domínguez', 'isabel.ibarra.1057@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (89, 1058, 'Patricia', 'Rodríguez Medina', 'patricia.rodriguez.1058@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (89, 1059, 'Verónica', 'Castillo Martínez', 'veronica.castillo.1059@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (89, 1060, 'Yolanda', 'Ramos Pérez', 'yolanda.ramos.1060@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (89, 1061, 'Gabriela', 'Morales Ramírez', 'gabriela.morales.1061@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (89, 1062, 'Luis', 'Luna Gómez', 'luis.luna.1062@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (89, 1063, 'María', 'Hernández Reyes', 'maria.hernandez.1063@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (89, 1064, 'Andrea', 'Ruiz Díaz', 'andrea.ruiz.1064@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (89, 1065, 'Roberto', 'Salinas Aguilar', 'roberto.salinas.1065@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (89, 1066, 'Rosa', 'Sánchez Castillo', 'rosa.sanchez.1066@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (89, 1067, 'Francisco', 'Romero Guzmán', 'francisco.romero.1067@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (89, 1068, 'Héctor', 'Domínguez Luna', 'hector.dominguez.1068@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (90, 1069, 'Ana', 'García Hernández', 'ana.garcia.1069@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (90, 1070, 'Paola', 'Díaz González', 'paola.diaz.1070@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (90, 1071, 'Ximena', 'Ibarra Sánchez', 'ximena.ibarra.1071@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (90, 1072, 'Carmen', 'Rodríguez Flores', 'carmen.rodriguez.1072@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (90, 1073, 'Laura', 'Castillo Vázquez', 'laura.castillo.1073@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (90, 1074, 'Raúl', 'Ramos Torres', 'raul.ramos.1074@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (90, 1075, 'Daniela', 'Morales Mendoza', 'daniela.morales.1075@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (90, 1076, 'Claudia', 'Luna Moreno', 'claudia.luna.1076@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (90, 1077, 'Eduardo', 'Hernández Álvarez', 'eduardo.hernandez.1077@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (90, 1078, 'Alejandra', 'Ruiz Ríos', 'alejandra.ruiz.1078@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (90, 1079, 'Luis', 'Salinas Rojas', 'luis.salinas.1079@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (90, 1080, 'Alberto', 'Sánchez Ibarra', 'alberto.sanchez.1080@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (91, 1081, 'Valeria', 'Gómez Rodríguez', 'valeria.gomez.1081@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (91, 1082, 'Mónica', 'Ríos Cruz', 'monica.rios.1082@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (91, 1083, 'Beatriz', 'García Morales', 'beatriz.garcia.1083@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (91, 1084, 'Mariana', 'Díaz Jiménez', 'mariana.diaz.1084@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (91, 1085, 'Jimena', 'Ibarra Ruiz', 'jimena.ibarra.1085@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (91, 1086, 'Juan', 'Rodríguez Ortiz', 'juan.rodriguez.1086@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (91, 1087, 'Karla', 'Castillo Romero', 'karla.castillo.1087@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (91, 1088, 'Isabel', 'Ramos Salazar', 'isabel.ramos.1088@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (91, 1089, 'Jorge', 'Morales Vega', 'jorge.morales.1089@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (91, 1090, 'Verónica', 'Luna Navarro', 'veronica.luna.1090@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (91, 1091, 'Raúl', 'Hernández Cervantes', 'raul.hernandez.1091@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (91, 1092, 'José', 'Ruiz Figueroa', 'jose.ruiz.1092@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (92, 1093, 'Andrea', 'Moreno Gómez', 'andrea.moreno.1093@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (92, 1094, 'Guadalupe', 'Figueroa Reyes', 'guadalupe.figueroa.1094@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (92, 1095, 'Rosa', 'Gómez Díaz', 'rosa.gomez.1095@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (92, 1096, 'Elena', 'Ríos Aguilar', 'elena.rios.1096@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (92, 1097, 'Norma', 'García Castillo', 'norma.garcia.1097@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (92, 1098, 'Roberto', 'Díaz Guzmán', 'roberto.diaz.1098@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (92, 1099, 'Adriana', 'Ibarra Luna', 'adriana.ibarra.1099@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (92, 1100, 'Ana', 'Rodríguez Campos', 'ana.rodriguez.1100@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (92, 1101, 'Héctor', 'Castillo Salinas', 'hector.castillo.1101@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (92, 1102, 'Ximena', 'Ramos Cortés', 'ximena.ramos.1102@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (92, 1103, 'Juan', 'Morales Domínguez', 'juan.morales.1103@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (92, 1104, 'Arturo', 'Luna Medina', 'arturo.luna.1104@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (93, 1105, 'Claudia', 'Navarro Torres', 'claudia.navarro.1105@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (93, 1106, 'Silvia', 'Pérez Mendoza', 'silvia.perez.1106@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (93, 1107, 'Alejandra', 'Moreno Moreno', 'alejandra.moreno.1107@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (93, 1108, 'Regina', 'Figueroa Álvarez', 'regina.figueroa.1108@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (93, 1109, 'Sofía', 'Gómez Ríos', 'sofia.gomez.1109@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (93, 1110, 'Eduardo', 'Ríos Rojas', 'eduardo.rios.1110@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (93, 1111, 'Teresa', 'García Ibarra', 'teresa.garcia.1111@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (93, 1112, 'Valeria', 'Díaz Delgado', 'valeria.diaz.1112@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (93, 1113, 'Alberto', 'Ibarra Ramos', 'alberto.ibarra.1113@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (93, 1114, 'Beatriz', 'Rodríguez Santos', 'beatriz.rodriguez.1114@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (93, 1115, 'Roberto', 'Castillo Hernández', 'roberto.castillo.1115@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (93, 1116, 'Diego', 'Ramos González', 'diego.ramos.1116@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (94, 1117, 'Isabel', 'Medina Ortiz', 'isabel.medina.1117@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (94, 1118, 'Patricia', 'Torres Romero', 'patricia.torres.1118@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (94, 1119, 'Verónica', 'Navarro Salazar', 'veronica.navarro.1119@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (94, 1120, 'Yolanda', 'Pérez Vega', 'yolanda.perez.1120@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (94, 1121, 'Gabriela', 'Moreno Navarro', 'gabriela.moreno.1121@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (94, 1122, 'Jorge', 'Figueroa Cervantes', 'jorge.figueroa.1122@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (94, 1123, 'María', 'Gómez Figueroa', 'maria.gomez.1123@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (94, 1124, 'Andrea', 'Ríos Carrillo', 'andrea.rios.1124@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (94, 1125, 'José', 'García García', 'jose.garcia.1125@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (94, 1126, 'Rosa', 'Díaz López', 'rosa.diaz.1126@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (94, 1127, 'Eduardo', 'Ibarra Rodríguez', 'eduardo.ibarra.1127@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (94, 1128, 'Ricardo', 'Rodríguez Cruz', 'ricardo.rodriguez.1128@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (95, 1129, 'Ana', 'Flores Guzmán', 'ana.flores.1129@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (95, 1130, 'Paola', 'Salazar Luna', 'paola.salazar.1130@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (95, 1131, 'Ximena', 'Medina Campos', 'ximena.medina.1131@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (95, 1132, 'Carmen', 'Torres Salinas', 'carmen.torres.1132@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (95, 1133, 'Laura', 'Navarro Cortés', 'laura.navarro.1133@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (95, 1134, 'Héctor', 'Pérez Domínguez', 'hector.perez.1134@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (95, 1135, 'Daniela', 'Moreno Medina', 'daniela.moreno.1135@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (95, 1136, 'Claudia', 'Figueroa Martínez', 'claudia.figueroa.1136@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (95, 1137, 'Arturo', 'Gómez Pérez', 'arturo.gomez.1137@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (95, 1138, 'Alejandra', 'Ríos Ramírez', 'alejandra.rios.1138@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (95, 1139, 'Jorge', 'García Gómez', 'jorge.garcia.1139@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (95, 1140, 'Manuel', 'Díaz Reyes', 'manuel.diaz.1140@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (96, 1141, 'Valeria', 'Ortiz Rojas', 'valeria.ortiz.1141@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (96, 1142, 'Mónica', 'Cortés Ibarra', 'monica.cortes.1142@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (96, 1143, 'Beatriz', 'Flores Delgado', 'beatriz.flores.1143@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (96, 1144, 'Mariana', 'Salazar Ramos', 'mariana.salazar.1144@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (96, 1145, 'Jimena', 'Medina Santos', 'jimena.medina.1145@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (96, 1146, 'Alberto', 'Torres Hernández', 'alberto.torres.1146@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (96, 1147, 'Karla', 'Navarro González', 'karla.navarro.1147@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (96, 1148, 'Isabel', 'Pérez Sánchez', 'isabel.perez.1148@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (96, 1149, 'Diego', 'Moreno Flores', 'diego.moreno.1149@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (96, 1150, 'Verónica', 'Figueroa Vázquez', 'veronica.figueroa.1150@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (96, 1151, 'Héctor', 'Gómez Torres', 'hector.gomez.1151@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (96, 1152, 'Miguel', 'Ríos Mendoza', 'miguel.rios.1152@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (97, 1153, 'Andrea', 'Campos Cervantes', 'andrea.campos.1153@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (97, 1154, 'Guadalupe', 'González Figueroa', 'guadalupe.gonzalez.1154@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (97, 1155, 'Rosa', 'Ortiz Carrillo', 'rosa.ortiz.1155@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (97, 1156, 'Elena', 'Cortés García', 'elena.cortes.1156@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (97, 1157, 'Norma', 'Flores López', 'norma.flores.1157@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (97, 1158, 'José', 'Salazar Rodríguez', 'jose.salazar.1158@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (97, 1159, 'Adriana', 'Medina Cruz', 'adriana.medina.1159@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (97, 1160, 'Ana', 'Torres Morales', 'ana.torres.1160@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (97, 1161, 'Ricardo', 'Navarro Jiménez', 'ricardo.navarro.1161@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (97, 1162, 'Ximena', 'Pérez Ruiz', 'ximena.perez.1162@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (97, 1163, 'Alberto', 'Moreno Ortiz', 'alberto.moreno.1163@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (97, 1164, 'Sergio', 'Figueroa Romero', 'sergio.figueroa.1164@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (98, 1165, 'Claudia', 'Santos Domínguez', 'claudia.santos.1165@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (98, 1166, 'Silvia', 'Jiménez Medina', 'silvia.jimenez.1166@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (98, 1167, 'Alejandra', 'Campos Martínez', 'alejandra.campos.1167@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (98, 1168, 'Regina', 'González Pérez', 'regina.gonzalez.1168@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (98, 1169, 'Sofía', 'Ortiz Ramírez', 'sofia.ortiz.1169@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (98, 1170, 'Arturo', 'Cortés Gómez', 'arturo.cortes.1170@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (98, 1171, 'Teresa', 'Flores Reyes', 'teresa.flores.1171@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (98, 1172, 'Valeria', 'Salazar Díaz', 'valeria.salazar.1172@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (98, 1173, 'Manuel', 'Medina Aguilar', 'manuel.medina.1173@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (98, 1174, 'Beatriz', 'Torres Castillo', 'beatriz.torres.1174@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (98, 1175, 'José', 'Navarro Guzmán', 'jose.navarro.1175@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (98, 1176, 'Carlos', 'Pérez Luna', 'carlos.perez.1176@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (99, 1177, 'Isabel', 'Cruz Hernández', 'isabel.cruz.1177@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (99, 1178, 'Patricia', 'Guzmán González', 'patricia.guzman.1178@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (99, 1179, 'Verónica', 'Santos Sánchez', 'veronica.santos.1179@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (99, 1180, 'Yolanda', 'Jiménez Flores', 'yolanda.jimenez.1180@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (99, 1181, 'Gabriela', 'Campos Vázquez', 'gabriela.campos.1181@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (99, 1182, 'Diego', 'González Torres', 'diego.gonzalez.1182@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (99, 1183, 'María', 'Ortiz Mendoza', 'maria.ortiz.1183@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (99, 1184, 'Andrea', 'Cortés Moreno', 'andrea.cortes.1184@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (99, 1185, 'Miguel', 'Flores Álvarez', 'miguel.flores.1185@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (99, 1186, 'Rosa', 'Salazar Ríos', 'rosa.salazar.1186@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (99, 1187, 'Arturo', 'Medina Rojas', 'arturo.medina.1187@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (99, 1188, 'Fernando', 'Torres Ibarra', 'fernando.torres.1188@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (100, 1189, 'Ana', 'Aguilar Rodríguez', 'ana.aguilar.1189@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (100, 1190, 'Paola', 'Delgado Cruz', 'paola.delgado.1190@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (100, 1191, 'Ximena', 'Cruz Morales', 'ximena.cruz.1191@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (100, 1192, 'Carmen', 'Guzmán Jiménez', 'carmen.guzman.1192@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (100, 1193, 'Laura', 'Santos Ruiz', 'laura.santos.1193@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (100, 1194, 'Ricardo', 'Jiménez Ortiz', 'ricardo.jimenez.1194@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (100, 1195, 'Daniela', 'Campos Romero', 'daniela.campos.1195@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (100, 1196, 'Claudia', 'González Salazar', 'claudia.gonzalez.1196@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (100, 1197, 'Sergio', 'Ortiz Vega', 'sergio.ortiz.1197@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (100, 1198, 'Alejandra', 'Cortés Navarro', 'alejandra.cortes.1198@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (100, 1199, 'Diego', 'Flores Cervantes', 'diego.flores.1199@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (100, 1200, 'Francisco', 'Salazar Figueroa', 'francisco.salazar.1200@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (101, 1201, 'Valeria', 'Rojas Gómez', 'valeria.rojas.1201@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (101, 1202, 'Mónica', 'López Reyes', 'monica.lopez.1202@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (101, 1203, 'Beatriz', 'Aguilar Díaz', 'beatriz.aguilar.1203@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (101, 1204, 'Mariana', 'Delgado Aguilar', 'mariana.delgado.1204@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (101, 1205, 'Jimena', 'Cruz Castillo', 'jimena.cruz.1205@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (101, 1206, 'Manuel', 'Guzmán Guzmán', 'manuel.guzman.1206@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (101, 1207, 'Karla', 'Santos Luna', 'karla.santos.1207@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (101, 1208, 'Isabel', 'Jiménez Campos', 'isabel.jimenez.1208@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (101, 1209, 'Carlos', 'Campos Salinas', 'carlos.campos.1209@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (101, 1210, 'Verónica', 'González Cortés', 'veronica.gonzalez.1210@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (101, 1211, 'Ricardo', 'Ortiz Domínguez', 'ricardo.ortiz.1211@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (101, 1212, 'Luis', 'Cortés Medina', 'luis.cortes.1212@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (102, 1213, 'Andrea', 'Carrillo Torres', 'andrea.carrillo.1213@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (102, 1214, 'Guadalupe', 'Reyes Mendoza', 'guadalupe.reyes.1214@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (102, 1215, 'Rosa', 'Rojas Moreno', 'rosa.rojas.1215@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (102, 1216, 'Elena', 'López Álvarez', 'elena.lopez.1216@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (102, 1217, 'Norma', 'Aguilar Ríos', 'norma.aguilar.1217@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (102, 1218, 'Miguel', 'Delgado Rojas', 'miguel.delgado.1218@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (102, 1219, 'Adriana', 'Cruz Ibarra', 'adriana.cruz.1219@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (102, 1220, 'Ana', 'Guzmán Delgado', 'ana.guzman.1220@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (102, 1221, 'Fernando', 'Santos Ramos', 'fernando.santos.1221@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (102, 1222, 'Ximena', 'Jiménez Santos', 'ximena.jimenez.1222@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (102, 1223, 'Manuel', 'Campos Hernández', 'manuel.campos.1223@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (102, 1224, 'Raúl', 'González González', 'raul.gonzalez.1224@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (103, 1225, 'Claudia', 'Ramírez Ortiz', 'claudia.ramirez.1225@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (103, 1226, 'Silvia', 'Álvarez Romero', 'silvia.alvarez.1226@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (103, 1227, 'Alejandra', 'Carrillo Salazar', 'alejandra.carrillo.1227@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (103, 1228, 'Regina', 'Reyes Vega', 'regina.reyes.1228@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (103, 1229, 'Sofía', 'Rojas Navarro', 'sofia.rojas.1229@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (103, 1230, 'Sergio', 'López Cervantes', 'sergio.lopez.1230@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (103, 1231, 'Teresa', 'Aguilar Figueroa', 'teresa.aguilar.1231@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (103, 1232, 'Valeria', 'Delgado Carrillo', 'valeria.delgado.1232@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (103, 1233, 'Francisco', 'Cruz García', 'francisco.cruz.1233@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (103, 1234, 'Beatriz', 'Guzmán López', 'beatriz.guzman.1234@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (103, 1235, 'Miguel', 'Santos Rodríguez', 'miguel.santos.1235@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (103, 1236, 'Juan', 'Jiménez Cruz', 'juan.jimenez.1236@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (104, 1237, 'Isabel', 'Mendoza Guzmán', 'isabel.mendoza.1237@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (104, 1238, 'Patricia', 'Cervantes Luna', 'patricia.cervantes.1238@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (104, 1239, 'Verónica', 'Ramírez Campos', 'veronica.ramirez.1239@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (104, 1240, 'Yolanda', 'Álvarez Salinas', 'yolanda.alvarez.1240@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (104, 1241, 'Gabriela', 'Carrillo Cortés', 'gabriela.carrillo.1241@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (104, 1242, 'Carlos', 'Reyes Domínguez', 'carlos.reyes.1242@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (104, 1243, 'María', 'Rojas Medina', 'maria.rojas.1243@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (104, 1244, 'Andrea', 'López Martínez', 'andrea.lopez.1244@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (104, 1245, 'Luis', 'Aguilar Pérez', 'luis.aguilar.1245@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (104, 1246, 'Rosa', 'Delgado Ramírez', 'rosa.delgado.1246@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (104, 1247, 'Sergio', 'Cruz Gómez', 'sergio.cruz.1247@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (104, 1248, 'Roberto', 'Guzmán Reyes', 'roberto.guzman.1248@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (105, 1249, 'Ana', 'Vega Rojas', 'ana.vega.1249@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (105, 1250, 'Paola', 'Martínez Ibarra', 'paola.martinez.1250@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (105, 1251, 'Ximena', 'Mendoza Delgado', 'ximena.mendoza.1251@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (105, 1252, 'Carmen', 'Cervantes Ramos', 'carmen.cervantes.1252@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (105, 1253, 'Laura', 'Ramírez Santos', 'laura.ramirez.1253@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (105, 1254, 'Fernando', 'Álvarez Hernández', 'fernando.alvarez.1254@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (105, 1255, 'Daniela', 'Carrillo González', 'daniela.carrillo.1255@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (105, 1256, 'Claudia', 'Reyes Sánchez', 'claudia.reyes.1256@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (105, 1257, 'Raúl', 'Rojas Flores', 'raul.rojas.1257@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (105, 1258, 'Alejandra', 'López Vázquez', 'alejandra.lopez.1258@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (105, 1259, 'Carlos', 'Aguilar Torres', 'carlos.aguilar.1259@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (105, 1260, 'Eduardo', 'Delgado Mendoza', 'eduardo.delgado.1260@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (106, 1261, 'Valeria', 'Domínguez Cervantes', 'valeria.dominguez.1261@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (106, 1262, 'Mónica', 'Vázquez Figueroa', 'monica.vazquez.1262@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (106, 1263, 'Beatriz', 'Vega Carrillo', 'beatriz.vega.1263@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (106, 1264, 'Mariana', 'Martínez García', 'mariana.martinez.1264@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (106, 1265, 'Jimena', 'Mendoza López', 'jimena.mendoza.1265@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (106, 1266, 'Francisco', 'Cervantes Rodríguez', 'francisco.cervantes.1266@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (106, 1267, 'Karla', 'Ramírez Cruz', 'karla.ramirez.1267@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (106, 1268, 'Isabel', 'Álvarez Morales', 'isabel.alvarez.1268@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (106, 1269, 'Juan', 'Carrillo Jiménez', 'juan.carrillo.1269@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (106, 1270, 'Verónica', 'Reyes Ruiz', 'veronica.reyes.1270@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (106, 1271, 'Fernando', 'Rojas Ortiz', 'fernando.rojas.1271@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (106, 1272, 'Jorge', 'López Romero', 'jorge.lopez.1272@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (107, 1273, 'Andrea', 'Sánchez Domínguez', 'andrea.sanchez.1273@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (107, 1274, 'Guadalupe', 'Romero Medina', 'guadalupe.romero.1274@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (107, 1275, 'Rosa', 'Domínguez Martínez', 'rosa.dominguez.1275@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (107, 1276, 'Elena', 'Vázquez Pérez', 'elena.vazquez.1276@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (107, 1277, 'Norma', 'Vega Ramírez', 'norma.vega.1277@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (107, 1278, 'Luis', 'Martínez Gómez', 'luis.martinez.1278@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (107, 1279, 'Adriana', 'Mendoza Reyes', 'adriana.mendoza.1279@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (107, 1280, 'Ana', 'Cervantes Díaz', 'ana.cervantes.1280@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (107, 1281, 'Roberto', 'Ramírez Aguilar', 'roberto.ramirez.1281@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (107, 1282, 'Ximena', 'Álvarez Castillo', 'ximena.alvarez.1282@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (107, 1283, 'Francisco', 'Carrillo Guzmán', 'francisco.carrillo.1283@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (107, 1284, 'Héctor', 'Reyes Luna', 'hector.reyes.1284@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (108, 1285, 'Claudia', 'Ruiz Hernández', 'claudia.ruiz.1285@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (108, 1286, 'Silvia', 'Salinas González', 'silvia.salinas.1286@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (108, 1287, 'Alejandra', 'Sánchez Sánchez', 'alejandra.sanchez.1287@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (108, 1288, 'Regina', 'Romero Flores', 'regina.romero.1288@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (108, 1289, 'Sofía', 'Domínguez Vázquez', 'sofia.dominguez.1289@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (108, 1290, 'Raúl', 'Vázquez Torres', 'raul.vazquez.1290@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (108, 1291, 'Teresa', 'Vega Mendoza', 'teresa.vega.1291@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (108, 1292, 'Valeria', 'Martínez Moreno', 'valeria.martinez.1292@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (108, 1293, 'Eduardo', 'Mendoza Álvarez', 'eduardo.mendoza.1293@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (108, 1294, 'Beatriz', 'Cervantes Ríos', 'beatriz.cervantes.1294@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (108, 1295, 'Luis', 'Ramírez Rojas', 'luis.ramirez.1295@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (108, 1296, 'Alberto', 'Álvarez Ibarra', 'alberto.alvarez.1296@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (109, 1297, 'Isabel', 'Luna Rodríguez', 'isabel.luna.1297@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (109, 1298, 'Patricia', 'Hernández Cruz', 'patricia.hernandez.1298@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (109, 1299, 'Verónica', 'Ruiz Morales', 'veronica.ruiz.1299@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (109, 1300, 'Yolanda', 'Salinas Jiménez', 'yolanda.salinas.1300@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (109, 1301, 'Gabriela', 'Sánchez Ruiz', 'gabriela.sanchez.1301@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (109, 1302, 'Juan', 'Romero Ortiz', 'juan.romero.1302@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (109, 1303, 'María', 'Domínguez Romero', 'maria.dominguez.1303@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (109, 1304, 'Andrea', 'Vázquez Salazar', 'andrea.vazquez.1304@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (109, 1305, 'Jorge', 'Vega Vega', 'jorge.vega.1305@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (109, 1306, 'Rosa', 'Martínez Navarro', 'rosa.martinez.1306@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (109, 1307, 'Raúl', 'Mendoza Cervantes', 'raul.mendoza.1307@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (109, 1308, 'José', 'Cervantes Figueroa', 'jose.cervantes.1308@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (110, 1309, 'Ana', 'Ramos Gómez', 'ana.ramos.1309@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (110, 1310, 'Paola', 'Morales Reyes', 'paola.morales.1310@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (110, 1311, 'Ximena', 'Luna Díaz', 'ximena.luna.1311@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (110, 1312, 'Carmen', 'Hernández Aguilar', 'carmen.hernandez.1312@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (110, 1313, 'Laura', 'Ruiz Castillo', 'laura.ruiz.1313@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (110, 1314, 'Roberto', 'Salinas Guzmán', 'roberto.salinas.1314@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (110, 1315, 'Daniela', 'Sánchez Luna', 'daniela.sanchez.1315@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (110, 1316, 'Claudia', 'Romero Campos', 'claudia.romero.1316@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (110, 1317, 'Héctor', 'Domínguez Salinas', 'hector.dominguez.1317@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (110, 1318, 'Alejandra', 'Vázquez Cortés', 'alejandra.vazquez.1318@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (110, 1319, 'Juan', 'Vega Domínguez', 'juan.vega.1319@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (110, 1320, 'Arturo', 'Martínez Medina', 'arturo.martinez.1320@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (111, 1321, 'Valeria', 'Rodríguez Torres', 'valeria.rodriguez.1321@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (111, 1322, 'Mónica', 'Castillo Mendoza', 'monica.castillo.1322@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (111, 1323, 'Beatriz', 'Ramos Moreno', 'beatriz.ramos.1323@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (111, 1324, 'Mariana', 'Morales Álvarez', 'mariana.morales.1324@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (111, 1325, 'Jimena', 'Luna Ríos', 'jimena.luna.1325@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (111, 1326, 'Eduardo', 'Hernández Rojas', 'eduardo.hernandez.1326@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (111, 1327, 'Karla', 'Ruiz Ibarra', 'karla.ruiz.1327@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (111, 1328, 'Isabel', 'Salinas Delgado', 'isabel.salinas.1328@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (111, 1329, 'Alberto', 'Sánchez Ramos', 'alberto.sanchez.1329@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (111, 1330, 'Verónica', 'Romero Santos', 'veronica.romero.1330@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (111, 1331, 'Roberto', 'Domínguez Hernández', 'roberto.dominguez.1331@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (111, 1332, 'Diego', 'Vázquez González', 'diego.vazquez.1332@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (112, 1333, 'Andrea', 'Díaz Ortiz', 'andrea.diaz.1333@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (112, 1334, 'Guadalupe', 'Ibarra Romero', 'guadalupe.ibarra.1334@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (112, 1335, 'Rosa', 'Rodríguez Salazar', 'rosa.rodriguez.1335@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (112, 1336, 'Elena', 'Castillo Vega', 'elena.castillo.1336@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (112, 1337, 'Norma', 'Ramos Navarro', 'norma.ramos.1337@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (112, 1338, 'Jorge', 'Morales Cervantes', 'jorge.morales.1338@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (112, 1339, 'Adriana', 'Luna Figueroa', 'adriana.luna.1339@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (112, 1340, 'Ana', 'Hernández Carrillo', 'ana.hernandez.1340@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (112, 1341, 'José', 'Ruiz García', 'jose.ruiz.1341@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (112, 1342, 'Ximena', 'Salinas López', 'ximena.salinas.1342@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (112, 1343, 'Eduardo', 'Sánchez Rodríguez', 'eduardo.sanchez.1343@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (112, 1344, 'Ricardo', 'Romero Cruz', 'ricardo.romero.1344@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (113, 1345, 'Claudia', 'Ríos Guzmán', 'claudia.rios.1345@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (113, 1346, 'Silvia', 'García Luna', 'silvia.garcia.1346@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (113, 1347, 'Alejandra', 'Díaz Campos', 'alejandra.diaz.1347@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (113, 1348, 'Regina', 'Ibarra Salinas', 'regina.ibarra.1348@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (113, 1349, 'Sofía', 'Rodríguez Cortés', 'sofia.rodriguez.1349@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (113, 1350, 'Héctor', 'Castillo Domínguez', 'hector.castillo.1350@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (113, 1351, 'Teresa', 'Ramos Medina', 'teresa.ramos.1351@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (113, 1352, 'Valeria', 'Morales Martínez', 'valeria.morales.1352@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (113, 1353, 'Arturo', 'Luna Pérez', 'arturo.luna.1353@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (113, 1354, 'Beatriz', 'Hernández Ramírez', 'beatriz.hernandez.1354@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (113, 1355, 'Jorge', 'Ruiz Gómez', 'jorge.ruiz.1355@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (113, 1356, 'Manuel', 'Salinas Reyes', 'manuel.salinas.1356@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (114, 1357, 'Isabel', 'Figueroa Rojas', 'isabel.figueroa.1357@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (114, 1358, 'Patricia', 'Gómez Ibarra', 'patricia.gomez.1358@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (114, 1359, 'Verónica', 'Ríos Delgado', 'veronica.rios.1359@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (114, 1360, 'Yolanda', 'García Ramos', 'yolanda.garcia.1360@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (114, 1361, 'Gabriela', 'Díaz Santos', 'gabriela.diaz.1361@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (114, 1362, 'Alberto', 'Ibarra Hernández', 'alberto.ibarra.1362@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (114, 1363, 'María', 'Rodríguez González', 'maria.rodriguez.1363@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (114, 1364, 'Andrea', 'Castillo Sánchez', 'andrea.castillo.1364@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (114, 1365, 'Diego', 'Ramos Flores', 'diego.ramos.1365@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (114, 1366, 'Rosa', 'Morales Vázquez', 'rosa.morales.1366@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (114, 1367, 'Héctor', 'Luna Torres', 'hector.luna.1367@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (114, 1368, 'Miguel', 'Hernández Mendoza', 'miguel.hernandez.1368@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00'),
    (115, 1369, 'Ana', 'Pérez Cervantes', 'ana.perez.1369@sonrisascristal.com', 'encargado', 'encargado', 'Preescolar', TRUE, '08:00', '17:00'),
    (115, 1370, 'Paola', 'Moreno Figueroa', 'paola.moreno.1370@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (115, 1371, 'Ximena', 'Figueroa Carrillo', 'ximena.figueroa.1371@sonrisascristal.com', 'staff', 'profesor', 'Lactantes', TRUE, '07:30', '15:30'),
    (115, 1372, 'Carmen', 'Gómez García', 'carmen.gomez.1372@sonrisascristal.com', 'staff', 'asistente', 'Lactantes', TRUE, '07:30', '15:30'),
    (115, 1373, 'Laura', 'Ríos López', 'laura.rios.1373@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (115, 1374, 'José', 'García Rodríguez', 'jose.garcia.1374@sonrisascristal.com', 'staff', 'profesor', 'Maternal', TRUE, '08:00', '16:00'),
    (115, 1375, 'Daniela', 'Díaz Cruz', 'daniela.diaz.1375@sonrisascristal.com', 'staff', 'asistente', 'Maternal', TRUE, '08:00', '16:00'),
    (115, 1376, 'Claudia', 'Ibarra Morales', 'claudia.ibarra.1376@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (115, 1377, 'Ricardo', 'Rodríguez Jiménez', 'ricardo.rodriguez.1377@sonrisascristal.com', 'staff', 'profesor', 'Preescolar', TRUE, '09:00', '17:00'),
    (115, 1378, 'Alejandra', 'Castillo Ruiz', 'alejandra.castillo.1378@sonrisascristal.com', 'staff', 'asistente', 'Preescolar', TRUE, '09:00', '17:00'),
    (115, 1379, 'Alberto', 'Ramos Ortiz', 'alberto.ramos.1379@sonrisascristal.com', 'staff', 'limpieza', 'Apoyo', TRUE, '07:00', '15:00'),
    (115, 1380, 'Sergio', 'Morales Romero', 'sergio.morales.1380@sonrisascristal.com', 'staff', 'limpieza', NULL, FALSE, '07:00', '15:00');

-- -------------------------------------------------------------------
-- Construccion: por cada estancia -> areas -> usuarios -> turnos
-- -------------------------------------------------------------------
DO $$
DECLARE
    d RECORD; e RECORD; a RECORD;
    v_dc UUID; v_area UUID; v_uid UUID; v_role UUID; v_pos UUID; wd INT;
    v_enc UUID; v_staff UUID;
BEGIN
    FOR d IN SELECT * FROM tmp_dc ORDER BY pin LOOP
        v_dc := add_daycare(d.name, d.address, 5, 15, 30);
        v_enc := NULL; v_staff := NULL;

        -- areas de la estancia
        FOR a IN SELECT * FROM (VALUES
            ('Lactantes', 2), ('Maternal', 2), ('Preescolar', 1), ('Apoyo', 1)
        ) AS x(nm, mn) LOOP
            PERFORM add_area(v_dc, a.nm, a.mn);
        END LOOP;

        -- empleados de la estancia
        FOR e IN SELECT * FROM tmp_emp WHERE pin = d.pin ORDER BY seq LOOP
            SELECT role_id     INTO v_role FROM roles     WHERE description = e.role;
            SELECT position_id INTO v_pos  FROM positions WHERE description = e.position;

            v_uid := add_user(v_dc, e.name, e.lastname, 'Test1234!', e.email, v_role, v_pos, e.is_active);

            IF e.role = 'encargado' THEN v_enc := v_uid; END IF;
            IF v_staff IS NULL AND e.role = 'staff' AND e.is_active THEN v_staff := v_uid; END IF;

            IF e.is_active AND e.area IS NOT NULL THEN
                SELECT area_id INTO v_area FROM area WHERE daycare_id = v_dc AND name = e.area;
                FOR wd IN 1..5 LOOP  -- Lunes a Viernes
                    PERFORM add_shift(v_uid, v_area, e.entry, e.exit,
                                      wd::smallint, CURRENT_DATE - 30, NULL, TRUE, NULL);
                END LOOP;
            END IF;
        END LOOP;

        -- REPORTES por estancia (al menos uno, para revisar por el administrador)
        -- 1 solicitud pendiente, creada por un empleado de la estancia
        IF v_staff IS NOT NULL THEN
            PERFORM add_request(
                v_staff,
                (CASE d.pin % 3 WHEN 0 THEN 'Vacation'
                                WHEN 1 THEN 'Sick Leave'
                                ELSE 'Personal Leave' END)::types_of_requests,
                'Pending'::status_of_requests,
                now() - ((d.pin % 7) + 1) * INTERVAL '1 day',
                NULL, NULL,
                (CASE d.pin % 3
                    WHEN 0 THEN 'Solicita vacaciones; pendiente de autorizacion.'
                    WHEN 1 THEN 'Incapacidad medica; adjunta justificante.'
                    ELSE 'Permiso personal por asunto familiar.' END)
            );
        END IF;

        -- 1 registro de historial (reporte de rotacion); el admin (encargada) es changed_by
        IF v_staff IS NOT NULL AND v_enc IS NOT NULL THEN
            PERFORM add_personnel_history(
                v_staff,
                (CASE d.pin % 2 WHEN 0 THEN 'Rotación de área' ELSE 'Cambio de puesto' END),
                CURRENT_DATE - ((d.pin % 20) + 1),
                (CASE d.pin % 2
                    WHEN 0 THEN 'Rotación de Lactantes a Maternal por cobertura de turno.'
                    ELSE 'Cambio de puesto: asistente a profesor.' END),
                v_enc
            );
        END IF;
    END LOOP;
END $$;

COMMIT;

-- Verificacion rapida (opcional):
--   SELECT count(*) FROM daycare;   -- +115
--   SELECT count(*) FROM users;     -- +1380
--   SELECT count(*) FROM area;      -- +460
--   SELECT count(*) FROM shift;     -- +3025 por dia * ... (ver reporte)


BEGIN;

-- ---------------------------------------------------------------------
-- 1) ASISTENCIAS de los ultimos 30 dias (incluido hoy)
--    Cada estancia tiene su propio "nivel de puntualidad" (60%-90% a tiempo),
--    asi el ranking y las estadisticas por estancia NO salen todas iguales.
--    Retardos: menor = 6-14 min, mayor = 16-28 min (umbrales de la estancia:
--    low_delay=5, medium_delay=15, absence=30).
--    Hoy solo se registra lo que ya "paso" a esta hora.
-- ---------------------------------------------------------------------
WITH today AS (
    SELECT (now() AT TIME ZONE 'America/Mexico_City')::date AS d
),
days AS (
    SELECT today.d - n AS d FROM today, generate_series(0, 29) AS n
),
base AS (
    SELECT s.user_id, s.shift_id, s.entry_hour, s.exit_hour, days.d,
           (hashtext(s.user_id::text || days.d::text)       & 2147483647) % 100 AS r,
           (hashtext(s.user_id::text || days.d::text || 'x') & 2147483647) % 100 AS r2,
           60 + (hashtext(a.daycare_id::text) & 2147483647) % 31                AS q
    FROM days
    JOIN shift s ON s.workday = EXTRACT(DOW FROM days.d)::smallint
                AND s.is_active
                AND s.valid_from <= days.d
                AND (s.valid_until IS NULL OR s.valid_until >= days.d)
    JOIN users u ON u.user_id = s.user_id AND u.is_active
    JOIN area  a ON a.area_id = s.area_id
),
typed AS (
    SELECT base.*,
           CASE WHEN r < q                         THEN 'Attended'
                WHEN r < q + (100 - q) * 60 / 100  THEN 'Late'
                WHEN r < q + (100 - q) * 85 / 100  THEN 'Absent'
                ELSE 'Left Early' END::status_of_attendance AS status
    FROM base
),
timed AS (
    SELECT typed.*,
           CASE status
               WHEN 'Attended'   THEN -(r2 % 6)
               WHEN 'Late'       THEN CASE WHEN r2 < 55 THEN 6 + r2 % 9 ELSE 16 + r2 % 13 END
               WHEN 'Left Early' THEN -(r2 % 4)
               ELSE 0 END AS offset_min
    FROM typed
)
INSERT INTO attendance (user_id, shift_id, attendance_date, check_in, check_out, status, notes, registered_by, uuid)
SELECT t.user_id, t.shift_id, t.d,
       CASE WHEN t.status = 'Absent' THEN NULL
            ELSE ((t.d + t.entry_hour) AT TIME ZONE 'America/Mexico_City')
                 + make_interval(mins => t.offset_min) END,
       CASE WHEN t.status = 'Absent' OR t.d = (SELECT d FROM today) THEN NULL
            ELSE ((t.d + t.exit_hour) AT TIME ZONE 'America/Mexico_City')
                 + make_interval(mins => CASE WHEN t.status = 'Left Early' THEN -30
                                              ELSE (t.r % 10) - 3 END) END,
       t.status,
       CASE t.status
           WHEN 'Late'       THEN CASE WHEN t.r % 2 = 0 THEN 'Tráfico' END
           WHEN 'Absent'     THEN CASE WHEN t.r % 2 = 0 THEN 'Enfermedad, justificada' ELSE 'Sin aviso' END
           WHEN 'Left Early' THEN 'Salida anticipada'
       END,
       t.user_id, gen_random_uuid()::text
FROM timed t
WHERE t.d < (SELECT d FROM today)
   OR (t.status <> 'Absent'
       AND ((t.d + t.entry_hour) AT TIME ZONE 'America/Mexico_City')
           + make_interval(mins => t.offset_min) <= now())
   OR (t.status = 'Absent'
       AND ((t.d + t.entry_hour) AT TIME ZONE 'America/Mexico_City')
           + interval '60 minutes' <= now())
ON CONFLICT DO NOTHING;

-- ---------------------------------------------------------------------
-- 2) SOLICITUDES con variedad (aprobadas, rechazadas, pendientes)
--    Las resuelve el encargado de la misma estancia. Si la estancia no
--    tiene encargado, solo se crean las pendientes.
-- ---------------------------------------------------------------------
INSERT INTO requests (user_id, type, status, request_date, resolved_at, resolved_by, notes)
SELECT p.user_id, v.type::types_of_requests, v.status::status_of_requests,
       now() - make_interval(days => v.days_ago),
       CASE WHEN v.status = 'Pending' THEN NULL
            ELSE now() - make_interval(days => v.days_ago - 1) END,
       CASE WHEN v.status = 'Pending' THEN NULL ELSE p.boss_id END,
       v.notes
FROM (
    SELECT u.user_id,
           row_number() OVER (PARTITION BY u.daycare_id ORDER BY u.email) AS rn,
           (SELECT b.user_id
              FROM users b JOIN roles rb ON rb.role_id = b.role_id
             WHERE b.daycare_id = u.daycare_id AND rb.description = 'encargado' AND b.is_active
             ORDER BY b.email LIMIT 1) AS boss_id
    FROM users u JOIN roles r ON r.role_id = u.role_id
    WHERE u.is_active AND r.description = 'staff'
) p
JOIN (VALUES
    (2, 'Sick Leave',     'Approved', 9,  'Incapacidad por gripe'),
    (3, 'Vacation',       'Rejected', 12, 'Periodo saturado, reagendar'),
    (4, 'Personal Leave', 'Pending',  1,  'Permiso para salir temprano'),
    (5, 'Vacation',       'Approved', 20, 'Vacaciones de verano reagendadas')
) AS v(rn, type, status, days_ago, notes) ON v.rn = p.rn
WHERE (v.status = 'Pending' OR p.boss_id IS NOT NULL)
  AND NOT EXISTS (SELECT 1 FROM requests q WHERE q.user_id = p.user_id AND q.notes = v.notes);

-- ---------------------------------------------------------------------
-- 3) HISTORIAL de personal
--    a) Alta ("Hired") para todo el personal activo que aun no tenga una.
--    b) Baja ("Terminated") para quien esta inactivo y no tenga una.
--    Lo registra el encargado de la estancia (o la propia persona si no hay).
-- ---------------------------------------------------------------------
INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
SELECT u.user_id, 'Hired',
       CURRENT_DATE - (30 + (hashtext(u.user_id::text) & 2147483647) % 300),
       'Alta inicial',
       COALESCE((SELECT b.user_id FROM users b JOIN roles rb ON rb.role_id = b.role_id
                  WHERE b.daycare_id = u.daycare_id AND rb.description = 'encargado' AND b.is_active
                  ORDER BY b.email LIMIT 1), u.user_id)
FROM users u JOIN roles r ON r.role_id = u.role_id
WHERE u.is_active AND r.description <> 'director'
  AND NOT EXISTS (SELECT 1 FROM personnel_history h WHERE h.user_id = u.user_id AND h.action = 'Hired');

INSERT INTO personnel_history (user_id, action, action_date, notes, changed_by)
SELECT u.user_id, 'Terminated', CURRENT_DATE - 5, 'Baja voluntaria',
       COALESCE((SELECT b.user_id FROM users b JOIN roles rb ON rb.role_id = b.role_id
                  WHERE b.daycare_id = u.daycare_id AND rb.description = 'encargado' AND b.is_active
                  ORDER BY b.email LIMIT 1), u.user_id)
FROM users u
WHERE NOT u.is_active
  AND NOT EXISTS (SELECT 1 FROM personnel_history h WHERE h.user_id = u.user_id AND h.action = 'Terminated');

-- ---------------------------------------------------------------------
-- 4) CODIGO DE INVITACION por estancia (para probar el alta de personal)
--    Codigo de 6 caracteres derivado del id de la estancia, siempre el mismo.
-- ---------------------------------------------------------------------
INSERT INTO invitation_code (daycare_id, code, role_id, position_id, name, lastname, is_active, expires_at)
SELECT d.daycare_id, 'C' || upper(substr(md5(d.daycare_id::text), 1, 5)),
       (SELECT role_id FROM roles WHERE description = 'staff'),
       (SELECT position_id FROM positions WHERE description = 'profesor'),
       'Nuevo', 'Ingreso', TRUE, now() + INTERVAL '30 days'
FROM daycare d
WHERE NOT EXISTS (SELECT 1 FROM invitation_code i WHERE i.daycare_id = d.daycare_id AND i.is_active)
ON CONFLICT DO NOTHING;

COMMIT;
