-- Сначала выполнить database/src/administration/functions/employees/create_employee.sql.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 4–12 ожидаются ошибки. Счётчики identity при откате не возвращаются.

-- 1. Оба глобальных администратора создают сотрудников и получают их ID.
-- Ожидаются два сотрудника; участие в проектах и административные роли не выдаются.
-- Ожидаемый SQLSTATE: 00000 (успех).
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

-- Ожидается 0 в обеих проверках.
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

-- После отката ожидается 0.
SELECT count(*)
FROM employees
WHERE full_name IN (
    'Проверка создания сотрудника: суперадминистратор',
    'Проверка создания сотрудника: системный администратор'
);

-- 2. Совпадающие ФИО допустимы: два сотрудника с разными ID.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

SELECT create_employee(1, 'Проверка создания сотрудника: тёзка');
SELECT create_employee(1, 'Проверка создания сотрудника: тёзка');

-- Ожидаются total = 2 и distinct_ids = 2.
SELECT count(*) AS total, count(DISTINCT employee_id) AS distinct_ids
FROM employees
WHERE full_name = 'Проверка создания сотрудника: тёзка';

ROLLBACK;

-- 3. Границы длины: 1 символ и 256 кириллических символов допустимы.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

SELECT create_employee(1, 'Я');
SELECT create_employee(1, repeat('Ж', 256));

-- Ожидается одна строка с name_length = 256.
SELECT employee_id, char_length(full_name) AS name_length
FROM employees
WHERE full_name = repeat('Ж', 256);

ROLLBACK;

-- 4. Проектный администратор не может создавать сотрудников организации.
-- Ожидаемый SQLSTATE: 42501.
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

-- 5. Обычный сотрудник: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-401, 'Проверка создания сотрудника: обычный автор');

SELECT create_employee(-401, 'Проверка создания сотрудника: запрещённая операция');

ROLLBACK;

-- 6. Неизвестный автор: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

SELECT create_employee(-999999, 'Проверка создания сотрудника: неизвестный автор');

ROLLBACK;

-- 7. Автор NULL: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

SELECT create_employee(NULL, 'Проверка создания сотрудника: автор NULL');

ROLLBACK;

-- 8. Пустое ФИО: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

SELECT create_employee(1, '');

ROLLBACK;

-- 9. ФИО из пробелов: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

SELECT create_employee(1, '   ');

ROLLBACK;

-- 10. ФИО NULL: ошибка NOT NULL для full_name.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

SELECT create_employee(1, NULL);

ROLLBACK;

-- 11. ФИО длиной 257 символов: ошибка ограничения varchar(256).
-- Ожидаемый SQLSTATE: 22001.
BEGIN;

SELECT create_employee(1, repeat('Ж', 257));

ROLLBACK;

-- 12. Успешное создание, затем ошибка: откатывается вся транзакция.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;

SELECT create_employee(1, 'Проверка создания сотрудника: полный откат');

-- Перед ошибкой ожидается 1.
SELECT count(*) FROM employees
WHERE full_name = 'Проверка создания сотрудника: полный откат';

SELECT create_employee(1, '');

ROLLBACK;

-- После отката ожидается 0: первая успешная вставка тоже отменена.
SELECT count(*) FROM employees
WHERE full_name = 'Проверка создания сотрудника: полный откат';
