BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект'), (-702, 'Тест: другой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -702, -701), (-702, -702, -702);

INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-702, 1, -701), (-702, 1, -702);

INSERT INTO project_roles (role_id, project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 'Читатель');
INSERT INTO role_requests (request_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);
INSERT INTO role_assignments (assignment_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);

SELECT count(*) AS memberships_before_2 FROM project_members WHERE employee_id = -702;
SELECT count(*) AS assignment_before_1 FROM role_assignments WHERE assignment_id = -701;

CALL delete_employee(-701, -702);

SELECT count(*) AS employee_0 FROM employees WHERE employee_id = -702;
SELECT count(*) AS memberships_0 FROM project_members WHERE employee_id = -702;
SELECT count(*) AS admin_assignments_0 FROM admin_assignments WHERE employee_id = -702;
SELECT count(*) AS requests_0 FROM role_requests WHERE request_id = -701;
SELECT count(*) AS assignments_0 FROM role_assignments WHERE assignment_id = -701;
SELECT count(*) AS projects_2 FROM projects WHERE project_id IN (-701, -702);
SELECT count(*) AS role_1 FROM project_roles WHERE role_id = -701;
SELECT count(*) AS grants_2 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'grant';
SELECT count(*) AS revokes_2 FROM admin_assignment_audit
WHERE employee_id = -702 AND action = 'revoke' AND actor_employee_id = -701;

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

CALL delete_employee(-701, -702);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-702, 2);

CALL delete_employee(-701, -702);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 3);

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-702, 2);

CALL delete_employee(-701, -702);

SELECT count(*) AS employee_0 FROM employees WHERE employee_id = -702;
SELECT count(*) AS grant_1 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'grant';
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -702 AND action = 'revoke' AND actor_employee_id = -701;

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

CALL delete_employee(-701, -702);
CALL delete_employee(-701, -702);

ROLLBACK;
