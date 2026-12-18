BEGIN;

SELECT create_employee(1, 'Проверка создания сотрудника: суперадминистратор');
SELECT create_employee(2, 'Проверка создания сотрудника: системный администратор');

SELECT employee_id, full_name
FROM employees
WHERE full_name IN (
    'Проверка создания сотрудника: суперадминистратор',
    'Проверка создания сотрудника: системный администратор'
)
ORDER BY employee_id;

SELECT count(*)
FROM project_members m
JOIN employees e USING (employee_id)
WHERE e.full_name IN (
    'Проверка создания сотрудника: суперадминистратор',
    'Проверка создания сотрудника: системный администратор'
);

SELECT count(*)
FROM admin_assignments a
JOIN employees e USING (employee_id)
WHERE e.full_name IN (
    'Проверка создания сотрудника: суперадминистратор',
    'Проверка создания сотрудника: системный администратор'
);

ROLLBACK;

SELECT count(*)
FROM employees
WHERE full_name IN (
    'Проверка создания сотрудника: суперадминистратор',
    'Проверка создания сотрудника: системный администратор'
);

BEGIN;

SELECT create_employee(1, 'Проверка создания сотрудника: тёзка');
SELECT create_employee(1, 'Проверка создания сотрудника: тёзка');

SELECT count(*) AS total, count(DISTINCT employee_id) AS distinct_ids
FROM employees
WHERE full_name = 'Проверка создания сотрудника: тёзка';

ROLLBACK;

BEGIN;

SELECT create_employee(1, 'Я');
SELECT create_employee(1, repeat('Ж', 256));

SELECT employee_id, char_length(full_name) AS name_length
FROM employees
WHERE full_name = repeat('Ж', 256);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-401, 'Проверка создания сотрудника: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-401, 'Проверка создания сотрудника: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-401, -401, -401);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-401, -401, 1, -401);

SELECT create_employee(-401, 'Проверка создания сотрудника: запрещённое создание');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-401, 'Проверка создания сотрудника: обычный автор');

SELECT create_employee(-401, 'Проверка создания сотрудника: запрещённая операция');

ROLLBACK;

BEGIN;

SELECT create_employee(-999999, 'Проверка создания сотрудника: неизвестный автор');

ROLLBACK;

BEGIN;

SELECT create_employee(NULL, 'Проверка создания сотрудника: автор NULL');

ROLLBACK;

BEGIN;

SELECT create_employee(1, '');

ROLLBACK;

BEGIN;

SELECT create_employee(1, '   ');

ROLLBACK;

BEGIN;

SELECT create_employee(1, NULL);

ROLLBACK;

BEGIN;

SELECT create_employee(1, repeat('Ж', 257));

ROLLBACK;

BEGIN;

SELECT create_employee(1, 'Проверка создания сотрудника: полный откат');

SELECT count(*) FROM employees
WHERE full_name = 'Проверка создания сотрудника: полный откат';

SELECT create_employee(1, '');

ROLLBACK;

SELECT count(*) FROM employees
WHERE full_name = 'Проверка создания сотрудника: полный откат';
