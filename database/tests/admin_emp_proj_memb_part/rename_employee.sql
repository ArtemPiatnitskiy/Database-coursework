-- Сначала выполнить database/src/functions/employees/rename_employee.sql.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 3–13 ожидаются ошибки. Счётчик identity аудита при откате не возвращается.

-- 1. Оба глобальных администратора меняют ФИО; повтор того же значения допустим.
-- Совпадающие ФИО у разных сотрудников допустимы.
-- ID сотрудника, участие в проекте и административное назначение сохраняются.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: исходное имя'),
       (-602, 'Проверка изменения ФИО: тёзка');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-601, -601, -601);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-601, -601, 1, -601);

SELECT rename_employee(1, -601, 'Проверка изменения ФИО: от суперадминистратора');
SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

SELECT rename_employee(2, -601, 'Проверка изменения ФИО: от системного администратора');
SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

SELECT rename_employee(2, -601, 'Проверка изменения ФИО: от системного администратора');
SELECT rename_employee(2, -601, 'Проверка изменения ФИО: тёзка');

-- Ожидаются два сотрудника с одинаковым ФИО и разными ID.
SELECT employee_id, full_name FROM employees
WHERE employee_id IN (-601, -602)
ORDER BY employee_id;

-- Ожидается одна строка: все три ID равны -601, ссылки сохранились.
SELECT e.employee_id, m.member_id, a.admin_assignment_id
FROM employees e
JOIN project_members m USING (employee_id)
JOIN admin_assignments a
    ON a.employee_id = m.employee_id AND a.project_id = m.project_id
WHERE e.employee_id = -601;

-- Ожидается 1: только grant из подготовки, переименование не меняет административные роли.
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -601;

ROLLBACK;

-- После отката ожидается 0 в обеих проверках.
SELECT count(*) FROM employees WHERE employee_id IN (-601, -602);
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -601;

-- 2. Границы длины: 1 символ и 256 кириллических символов допустимы.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: границы длины');

SELECT rename_employee(1, -601, 'Я');
SELECT char_length(full_name) AS name_length FROM employees WHERE employee_id = -601;

SELECT rename_employee(1, -601, repeat('Ж', 256));
SELECT char_length(full_name) AS name_length FROM employees WHERE employee_id = -601;

-- Ожидаемые длины в двух результатах: 1 и 256.
ROLLBACK;

-- 3. Проектный администратор не может менять даже собственное ФИО.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-601, -601, -601);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-601, -601, 1, -601);

SELECT rename_employee(-601, -601, 'Проверка изменения ФИО: запрещённое изменение');

ROLLBACK;

-- 4. Обычный сотрудник не может менять даже собственное ФИО.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: обычный сотрудник');

SELECT rename_employee(-601, -601, 'Проверка изменения ФИО: запрещённое изменение');

ROLLBACK;

-- 5. Неизвестный автор: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: неизвестный автор');

SELECT rename_employee(-999999, -601, 'Проверка изменения ФИО: новое имя');

ROLLBACK;

-- 6. Автор NULL: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: автор NULL');

SELECT rename_employee(NULL, -601, 'Проверка изменения ФИО: новое имя');

ROLLBACK;

-- 7. Неизвестный сотрудник: ожидается «Сотрудник -999999 не найден».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;

SELECT rename_employee(1, -999999, 'Проверка изменения ФИО: неизвестный сотрудник');

ROLLBACK;

-- 8. ID сотрудника NULL: ожидается «Сотрудник <NULL> не найден».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;

SELECT rename_employee(1, NULL, 'Проверка изменения ФИО: сотрудник NULL');

ROLLBACK;

-- 9. Пустое ФИО: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: пустое значение');

SELECT rename_employee(1, -601, '');

ROLLBACK;

-- 10. ФИО из пробелов: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: пробелы');

SELECT rename_employee(1, -601, '   ');

ROLLBACK;

-- 11. ФИО NULL: ошибка NOT NULL для full_name.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: ФИО NULL');

SELECT rename_employee(1, -601, NULL);

ROLLBACK;

-- 12. ФИО длиной 257 символов: ошибка ограничения varchar(256).
-- Ожидаемый SQLSTATE: 22001.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: превышение длины');

SELECT rename_employee(1, -601, repeat('Ж', 257));

ROLLBACK;

-- 13. Успешное переименование, затем ошибка: откатывается вся транзакция.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: исходное имя');

SELECT rename_employee(1, -601, 'Проверка изменения ФИО: успешное изменение до ошибки');

-- До ошибки видна строка с новым ФИО.
SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

SELECT rename_employee(1, -601, '');

ROLLBACK;

-- После отката ожидается 0: отменились и подготовка, и успешное переименование.
SELECT count(*) FROM employees WHERE employee_id = -601;
