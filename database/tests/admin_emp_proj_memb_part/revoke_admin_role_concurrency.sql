BEGIN;

CALL revoke_admin_role(1, 4);

ROLLBACK;

BEGIN;
CALL revoke_admin_role(1, 4);

ROLLBACK;

SELECT * FROM admin_assignments WHERE admin_assignment_id = 4;



BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-201, 'Проверка конкуренции: отзыв с COMMIT');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-201, 'Проверка конкуренции административных отзывов');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-201, -201, -201);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-201, -201, 1, -201);

COMMIT;

BEGIN ISOLATION LEVEL READ COMMITTED;
CALL revoke_admin_role(1, -201);

BEGIN ISOLATION LEVEL READ COMMITTED;
CALL revoke_admin_role(2, -201);

COMMIT;

ROLLBACK;

SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = -201;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -201
ORDER BY audit_id;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

DELETE FROM admin_assignments WHERE admin_assignment_id = -201;
DELETE FROM employees WHERE employee_id = -201;
DELETE FROM projects WHERE project_id = -201;
DELETE FROM admin_assignment_audit WHERE employee_id = -201;

COMMIT;
