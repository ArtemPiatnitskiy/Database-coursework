BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: первый сотрудник'),
       (-302, 'Проверка участия: второй сотрудник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: первый проект'),
       (-302, 'Проверка участия: второй проект');

SELECT add_project_member(1, -301, -301);
SELECT add_project_member(2, -302, -301);
SELECT add_project_member(1, -301, -302);
SELECT add_project_member(2, 2, -302);

SELECT member_id, employee_id, project_id
FROM project_members
WHERE project_id IN (-301, -302)
ORDER BY project_id, employee_id;

SELECT count(*) FROM admin_assignments
WHERE employee_id IN (-301, -302) OR project_id IN (-301, -302);
SELECT count(*) FROM admin_assignment_audit
WHERE employee_id IN (-301, -302) OR project_id IN (-301, -302);

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id IN (-301, -302);
SELECT count(*) FROM projects WHERE project_id IN (-301, -302);
SELECT count(*) FROM project_members WHERE project_id IN (-301, -302);

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: проектный администратор'),
       (-302, 'Проверка участия: новый участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: свой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-301, -301, -301);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-301, -301, 1, -301);

SELECT add_project_member(-301, -302, -301);

SELECT member_id, employee_id, project_id
FROM project_members
WHERE employee_id = -302 AND project_id = -301;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: проектный администратор'),
       (-302, 'Проверка участия: новый участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: свой проект'),
       (-302, 'Проверка участия: чужой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-301, -301, -301);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-301, -301, 1, -301);

SELECT add_project_member(-301, -302, -302);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: обычный участник'),
       (-302, 'Проверка участия: новый участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: проект обычного участника');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-301, -301, -301);

SELECT add_project_member(-301, -302, -301);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный автор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный автор');

SELECT add_project_member(-999999, -301, -301);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: автор NULL');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: автор NULL');

SELECT add_project_member(NULL, -301, -301);

ROLLBACK;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный сотрудник');

SELECT add_project_member(1, -999999, -301);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный проект');

SELECT add_project_member(1, -301, -999999);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: повторное добавление');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: повторное добавление');

SELECT add_project_member(1, -301, -301);

SELECT count(*) FROM project_members WHERE employee_id = -301 AND project_id = -301;

SELECT add_project_member(1, -301, -301);

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id = -301;
SELECT count(*) FROM projects WHERE project_id = -301;
SELECT count(*) FROM project_members WHERE employee_id = -301 OR project_id = -301;

BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: сотрудник NULL');

SELECT add_project_member(1, NULL, -301);

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: проект NULL');

SELECT add_project_member(1, -301, NULL);

ROLLBACK;
