BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-501, 'Проверка конкуренции выдачи: первый получатель'),
       (-502, 'Проверка конкуренции выдачи: второй получатель'),
       (-503, 'Проверка конкуренции выдачи: конфликт с COMMIT'),
       (-504, 'Проверка конкуренции выдачи: конфликт с ROLLBACK');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-501, 'Проверка конкуренции административных выдач');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-501, -501, -501), (-502, -502, -501),
       (-503, -503, -501), (-504, -504, -501);

COMMIT;


BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -501, 'project_admin', -501);

BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -502, 'project_admin', -501);

COMMIT;

SELECT audit_id, actor_employee_id, action, employee_id
FROM admin_assignment_audit
WHERE employee_id IN (-501, -502)
ORDER BY audit_id;

COMMIT;

SELECT audit_id, actor_employee_id, action, employee_id
FROM admin_assignment_audit
WHERE employee_id IN (-501, -502)
ORDER BY audit_id;


BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -503, 'project_admin', -501);

BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -503, 'project_admin', -501);

COMMIT;

ROLLBACK;

SELECT count(*) FROM admin_assignments
WHERE employee_id = -503 AND project_id = -501;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -503
ORDER BY audit_id;


BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(1, -504, 'project_admin', -501);

BEGIN ISOLATION LEVEL READ COMMITTED;
SELECT grant_admin_role(2, -504, 'project_admin', -501);

ROLLBACK;

COMMIT;

SELECT count(*) FROM admin_assignments
WHERE employee_id = -504 AND project_id = -501;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -504
ORDER BY audit_id;


BEGIN;
SET LOCAL app.actor_employee_id = '1';

DELETE FROM admin_assignments
WHERE employee_id IN (-501, -502, -503, -504) AND project_id = -501;

DELETE FROM employees WHERE employee_id IN (-501, -502, -503, -504);
DELETE FROM projects WHERE project_id = -501;
DELETE FROM admin_assignment_audit WHERE employee_id IN (-501, -502, -503, -504);

COMMIT;
