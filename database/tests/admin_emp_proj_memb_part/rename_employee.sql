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

CALL rename_employee(1, -601, 'Проверка изменения ФИО: от суперадминистратора');
SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

CALL rename_employee(2, -601, 'Проверка изменения ФИО: от системного администратора');
SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

CALL rename_employee(2, -601, 'Проверка изменения ФИО: от системного администратора');
CALL rename_employee(2, -601, 'Проверка изменения ФИО: тёзка');

SELECT employee_id, full_name FROM employees
WHERE employee_id IN (-601, -602)
ORDER BY employee_id;

SELECT e.employee_id, m.member_id, a.admin_assignment_id
FROM employees e
JOIN project_members m USING (employee_id)
JOIN admin_assignments a
    ON a.employee_id = m.employee_id AND a.project_id = m.project_id
WHERE e.employee_id = -601;

SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -601;

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id IN (-601, -602);
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -601;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: границы длины');

CALL rename_employee(1, -601, 'Я');
SELECT char_length(full_name) AS name_length FROM employees WHERE employee_id = -601;

CALL rename_employee(1, -601, repeat('Ж', 256));
SELECT char_length(full_name) AS name_length FROM employees WHERE employee_id = -601;

ROLLBACK;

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

CALL rename_employee(-601, -601, 'Проверка изменения ФИО: запрещённое изменение');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: обычный сотрудник');

CALL rename_employee(-601, -601, 'Проверка изменения ФИО: запрещённое изменение');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: неизвестный автор');

CALL rename_employee(-999999, -601, 'Проверка изменения ФИО: новое имя');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: автор NULL');

CALL rename_employee(NULL, -601, 'Проверка изменения ФИО: новое имя');

ROLLBACK;

BEGIN;

CALL rename_employee(1, -999999, 'Проверка изменения ФИО: неизвестный сотрудник');

ROLLBACK;

BEGIN;

CALL rename_employee(1, NULL, 'Проверка изменения ФИО: сотрудник NULL');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: пустое значение');

CALL rename_employee(1, -601, '');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: пробелы');

CALL rename_employee(1, -601, '   ');

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: ФИО NULL');

CALL rename_employee(1, -601, NULL);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: превышение длины');

CALL rename_employee(1, -601, repeat('Ж', 257));

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-601, 'Проверка изменения ФИО: исходное имя');

CALL rename_employee(1, -601, 'Проверка изменения ФИО: успешное изменение до ошибки');

SELECT employee_id, full_name FROM employees WHERE employee_id = -601;

CALL rename_employee(1, -601, '');

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id = -601;
