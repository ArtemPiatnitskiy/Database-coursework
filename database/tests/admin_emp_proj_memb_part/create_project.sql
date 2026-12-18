-- Сначала выполнить database/src/administration/functions/projects/create_project.sql.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 2 и 4–12 ожидаются ошибки. Счётчики identity при откате не возвращаются.

-- 1. Оба глобальных администратора создают проекты и получают их ID.
-- Ожидаются два проекта; участники и административные назначения автоматически не создаются.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

SELECT create_project(1, 'Проверка создания проекта: суперадминистратор');
SELECT create_project(2, 'Проверка создания проекта: системный администратор');

SELECT project_id, name
FROM projects
WHERE name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
)
ORDER BY project_id;

-- Ожидается 0 во всех трёх проверках.
SELECT count(*)
FROM project_members m
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

SELECT count(*)
FROM admin_assignments a
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

SELECT count(*)
FROM admin_assignment_audit a
JOIN projects p USING (project_id)
WHERE p.name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

ROLLBACK;

-- После отката ожидается 0.
SELECT count(*)
FROM projects
WHERE name IN (
    'Проверка создания проекта: суперадминистратор',
    'Проверка создания проекта: системный администратор'
);

-- 2. Повторное название: ошибка UNIQUE projects_name_unique.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;

SELECT create_project(1, 'Проверка создания проекта: одинаковое название');

-- До повторной вставки ожидается 1.
SELECT count(*) AS projects_1
FROM projects
WHERE name = 'Проверка создания проекта: одинаковое название';

SELECT create_project(1, 'Проверка создания проекта: одинаковое название');

ROLLBACK;

-- После ошибки и отката ожидается 0: первая вставка тоже отменена.
SELECT count(*) AS projects_0 FROM projects
WHERE name = 'Проверка создания проекта: одинаковое название';

-- 3. Границы длины: 1 символ и 256 кириллических символов допустимы.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

SELECT create_project(1, 'П');
SELECT create_project(1, repeat('Ж', 256));

-- Ожидается одна строка с name_length = 256.
SELECT project_id, char_length(name) AS name_length
FROM projects
WHERE name = repeat('Ж', 256);

ROLLBACK;

-- 4. Проектный администратор не может создавать новые проекты.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: исходный проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 1, -701);

SELECT create_project(-701, 'Проверка создания проекта: запрещённое создание');

ROLLBACK;

-- 5. Обычный сотрудник: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Проверка создания проекта: обычный автор');

SELECT create_project(-701, 'Проверка создания проекта: запрещённая операция');

ROLLBACK;

-- 6. Неизвестный автор: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

SELECT create_project(-999999, 'Проверка создания проекта: неизвестный автор');

ROLLBACK;

-- 7. Автор NULL: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

SELECT create_project(NULL, 'Проверка создания проекта: автор NULL');

ROLLBACK;

-- 8. Пустое название: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

SELECT create_project(1, '');

ROLLBACK;

-- 9. Название из пробелов: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

SELECT create_project(1, '   ');

ROLLBACK;

-- 10. Название NULL: ошибка NOT NULL для name.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

SELECT create_project(1, NULL);

ROLLBACK;

-- 11. Название длиной 257 символов: ошибка ограничения varchar(256).
-- Ожидаемый SQLSTATE: 22001.
BEGIN;

SELECT create_project(1, repeat('Ж', 257));

ROLLBACK;

-- 12. Успешное создание, затем ошибка: откатывается вся транзакция.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;

SELECT create_project(1, 'Проверка создания проекта: полный откат');

-- Перед ошибкой ожидается 1.
SELECT count(*) FROM projects
WHERE name = 'Проверка создания проекта: полный откат';

SELECT create_project(1, '');

ROLLBACK;

-- После отката ожидается 0: первая успешная вставка тоже отменена.
SELECT count(*) FROM projects
WHERE name = 'Проверка создания проекта: полный откат';
