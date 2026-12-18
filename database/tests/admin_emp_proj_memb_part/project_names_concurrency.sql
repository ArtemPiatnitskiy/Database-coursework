-- Две консоли, одна база access_control_dev. Выполнять по шагам.
-- Только отдельная тестовая строка; после проверки выполнить очистку.
-- Сотрудник 1 — superadmin, сотрудник 2 — system_admin.

-- 1. До проверки ожидается 0; иначе остановиться и выбрать другое тестовое название.
SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';

-- 2. Консоль A: создать проект, оставив транзакцию открытой.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT create_project(1, 'Проверка уникальности названия проекта: конкуренция');

-- 3. Консоль B: тот же запрос от другого администратора должен ждать.
BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT create_project(2, 'Проверка уникальности названия проекта: конкуренция');

-- 4. Консоль A: зафиксировать создание.
COMMIT;

-- 5. Консоль B: ожидается unique_violation (23505), projects_name_unique.
ROLLBACK;

-- 6. Ожидается 1: второй проект не создан.
SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';

-- 7. Адресная очистка: удалить только созданную в этом сценарии строку.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT delete_project(1, project_id) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';
COMMIT;

-- После очистки ожидается 0.
SELECT count(*) FROM projects
WHERE name = 'Проверка уникальности названия проекта: конкуренция';
