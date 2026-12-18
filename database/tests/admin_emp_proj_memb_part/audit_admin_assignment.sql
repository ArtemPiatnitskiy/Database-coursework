BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: получатель');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита административных назначений');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(2, -101, 'project_admin', -101);

CALL revoke_admin_role(1, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: system_admin'),
       (-102, 'Проверка аудита: superadmin');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL), (-102, -102, 3, NULL);

DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102);

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102)
ORDER BY employee_id, audit_id;

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: исключаемый участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита каскадного отзыва');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(1, -101, 'project_admin', -101);

SET LOCAL app.actor_employee_id = '2';
DELETE FROM project_members WHERE member_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: автор не указан');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

ROLLBACK;

SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = -101;

BEGIN;
SET LOCAL app.actor_employee_id = '';

DELETE FROM admin_assignments WHERE admin_assignment_id = 4;

ROLLBACK;

SELECT count(*) FROM admin_assignments WHERE admin_assignment_id = 4;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: удаляемый сотрудник');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

DELETE FROM employees WHERE employee_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;
SELECT count(*) FROM employees WHERE employee_id = -101;

ROLLBACK;

SELECT NULLIF(current_setting('app.actor_employee_id', true), '') AS actor_after_rollback;

BEGIN;
SET LOCAL app.actor_employee_id = '999999';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: смена автора');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка смены автора');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

SELECT grant_admin_role(1, -101, 'project_admin', -101);
CALL revoke_admin_role(2, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

ROLLBACK;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: самостоятельный отзыв');

SELECT grant_admin_role(1, -101, 'superadmin');
CALL revoke_admin_role(-101, admin_assignment_id)
FROM admin_assignments
WHERE employee_id = -101 AND project_id IS NULL;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

SELECT count(*) FROM admin_assignments WHERE employee_id = -101;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: первый администратор'),
       (-102, 'Проверка аудита: второй администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: удаляемый проект'),
       (-102, 'Проверка аудита: сохраняемый проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101), (-102, -102, -101), (-103, -101, -102);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 1, -101), (-102, -102, 1, -101), (-103, -101, 1, -102);

SET LOCAL app.actor_employee_id = '2';
DELETE FROM projects WHERE project_id = -101;

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102)
ORDER BY audit_id;

SELECT admin_assignment_id, employee_id, project_id
FROM admin_assignments
WHERE employee_id IN (-101, -102)
ORDER BY admin_assignment_id;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: project_admin'),
       (-102, 'Проверка аудита: system_admin'),
       (-103, 'Проверка аудита: superadmin');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка массовых событий аудита');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-101, -101, -101);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 1, -101), (-102, -102, 2, NULL), (-103, -103, 3, NULL);

DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102, -103);
DELETE FROM admin_assignments WHERE admin_assignment_id IN (-101, -102, -103);

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102, -103)
ORDER BY employee_id, audit_id;

SELECT action, count(*)
FROM admin_assignment_audit
WHERE employee_id IN (-101, -102, -103)
GROUP BY action
ORDER BY action;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = 'not-an-id';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: неверный формат автора');

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-101, -101, 2, NULL);

ROLLBACK;

SELECT count(*) FROM admin_assignments WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;

BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-101, 'Проверка аудита: полный откат');

SELECT grant_admin_role(1, -101, 'system_admin');

SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM admin_assignment_audit
WHERE employee_id = -101
ORDER BY audit_id;

SELECT grant_admin_role(1, -101, 'superadmin');

ROLLBACK;

SELECT count(*) FROM employees WHERE employee_id = -101;
SELECT count(*) FROM admin_assignments WHERE employee_id = -101;
SELECT count(*) FROM admin_assignment_audit WHERE employee_id = -101;
