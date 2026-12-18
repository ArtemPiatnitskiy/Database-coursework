SELECT count(*) AS employees_0 FROM employees WHERE employee_id IN (-801, -802);
SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;

BEGIN;
SET LOCAL app.actor_employee_id = '-801';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Тест конкуренции: автор'), (-802, 'Тест конкуренции: участник');
INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Тест конкуренции: проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -802, -801);

INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-801, 2, NULL), (-802, 1, -801);

COMMIT;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);

COMMIT;

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
CALL delete_project(-801, -801);
ROLLBACK;

SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -802 AND action = 'revoke' AND actor_employee_id = -801;

BEGIN;
SET LOCAL app.actor_employee_id = '-801';

DELETE FROM projects WHERE project_id = -801;
DELETE FROM employees WHERE employee_id IN (-801, -802);
DELETE FROM admin_assignment_audit
WHERE actor_employee_id = -801 AND employee_id IN (-801, -802);

COMMIT;

SELECT count(*) AS employees_0 FROM employees WHERE employee_id IN (-801, -802);
SELECT count(*) AS project_0 FROM projects WHERE project_id = -801;
SELECT count(*) AS audit_0 FROM admin_assignment_audit
WHERE actor_employee_id = -801 AND employee_id IN (-801, -802);
