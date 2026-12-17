-- Размеры трёх вариантов. Большой профиль вдвое больше основного.
CREATE TEMP TABLE seed_config ON COMMIT DROP AS
SELECT profile.*, current_setting('seed.years')::integer AS years
FROM (VALUES
    ('small', 30, 24, 6),
    ('main', 50000, 47500, 2000),
    ('stress', 100000, 95000, 4000)
) AS profile(name, employee_count, active_employee_count, project_count)
WHERE name = current_setting('seed.profile');

CREATE TEMP TABLE seed_period ON COMMIT DROP AS
SELECT make_timestamptz(extract(year FROM as_of)::integer - config.years + 1,
                       1, 1, 0, 0, 0, 'UTC') AS starts_at,
       (as_of + 1)::timestamp AT TIME ZONE 'UTC' AS ends_at
FROM seed_config config
CROSS JOIN (SELECT current_setting('seed.as_of')::date AS as_of) parameters;

-- В каждом блоке из 20 проектов: 1 крупный, 4 средних, 14 малых и 1 пустой.
CREATE TEMP TABLE seed_projects ON COMMIT DROP AS
SELECT n AS project_id, 'Проект ' || lpad(n::text, 4, '0') AS name,
       CASE WHEN config.name = 'small' THEN (ARRAY[12,10,8,6,4,0])[n]
            WHEN position = 1 THEN 200 WHEN position <= 5 THEN 100
            WHEN position <= 19 THEN 25 ELSE 0 END AS member_count,
       CASE WHEN config.name = 'small' THEN (ARRAY[10,8,6,5,4,0])[n]
            WHEN position = 1 THEN 80 WHEN position <= 5 THEN 40
            WHEN position <= 19 THEN 12 ELSE 0 END AS document_count,
       CASE WHEN config.name = 'small' THEN (ARRAY[2,1,1,1,0,0])[n]
            WHEN position = 1 THEN 5 WHEN position <= 5 THEN 4
            WHEN position <= 12 THEN 3 WHEN position = 13 THEN 2
            WHEN position <= 19 THEN 1 ELSE 0 END AS admin_count
FROM seed_config config
CROSS JOIN LATERAL generate_series(1, config.project_count) n
CROSS JOIN LATERAL (SELECT 1 + (n - 1) % 20 AS position) numbered;

-- Данные готовятся отдельно, чтобы один набор можно было загрузить INSERT или функциями.
CREATE TEMP TABLE seed_employees ON COMMIT DROP AS
SELECT n AS employee_id,
       (ARRAY['Иванов','Петров','Смирнов','Кузнецов','Попов','Соколов','Лебедев','Козлов','Новиков','Морозов'])[1 + (n - 1) % 10]
       || ' ' || (ARRAY['Александр','Дмитрий','Максим','Сергей','Андрей','Алексей','Михаил','Илья','Роман','Никита'])[1 + ((n - 1) / 10) % 10]
       || ' ' || (ARRAY['Александрович','Дмитриевич','Сергеевич','Андреевич','Алексеевич','Михайлович','Игоревич','Владимирович','Олегович','Николаевич'])[1 + ((n - 1) / 100) % 10]
       AS full_name
FROM seed_config config CROSS JOIN LATERAL generate_series(1, config.employee_count) n;

-- ROW_NUMBER последовательно нумерует участия; остаток от деления выбирает сотрудника.
CREATE TEMP TABLE seed_members ON COMMIT DROP AS
WITH numbered AS (
    SELECT row_number() OVER (ORDER BY p.project_id, position) AS member_id,
           p.project_id, position
    FROM seed_projects p CROSS JOIN LATERAL generate_series(1, p.member_count) position
)
SELECT member_id, 4 + (member_id - 1) % config.active_employee_count AS employee_id,
       project_id, position
FROM numbered CROSS JOIN seed_config config;

-- Во второй половине проектов берём других сотрудников, чтобы 5000 назначений
-- основного профиля действительно приходились на 5000 разных проектных администраторов.
CREATE TEMP TABLE seed_admins ON COMMIT DROP AS
SELECT 3 + row_number() OVER (ORDER BY p.project_id, slot) AS assignment_id,
       m.employee_id, p.project_id, slot
FROM seed_projects p CROSS JOIN seed_config config
CROSS JOIN LATERAL generate_series(1, p.admin_count) slot
JOIN seed_members m ON m.project_id = p.project_id
    AND m.position = slot + CASE WHEN config.name <> 'small'
                                     AND p.project_id > config.project_count / 2 THEN 10 ELSE 0 END;

-- Дополнительный администратор крупного проекта работал в 2022–2023 годах и был отозван.
CREATE TEMP TABLE seed_admin_lifecycle ON COMMIT DROP AS
SELECT n::bigint AS assignment_id, n::bigint AS employee_id, NULL::bigint AS project_id,
       CASE WHEN n = 1 THEN 'superadmin' ELSE 'system_admin' END AS code,
       period.starts_at + interval '8 hours' AS issued_at, NULL::timestamptz AS revoked_at
FROM generate_series(1, 3) n CROSS JOIN seed_period period
UNION ALL
SELECT assignment_id, employee_id, project_id, 'project_admin',
       period.starts_at + interval '9 hours', NULL::timestamptz
FROM seed_admins CROSS JOIN seed_period period
UNION ALL
SELECT 3 + (SELECT count(*) FROM seed_admins)
           + row_number() OVER (ORDER BY p.project_id),
       m.employee_id, p.project_id, 'project_admin',
       period.starts_at + interval '10 hours',
       period.starts_at + interval '1 year 5 months 14 days 17 hours'
FROM seed_projects p JOIN seed_members m ON m.project_id = p.project_id AND m.position = p.member_count
CROSS JOIN seed_period period
WHERE p.project_id % 20 = 1;
