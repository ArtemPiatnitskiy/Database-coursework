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
VALUES (-702, 2, NULL), (-702, 1, -701), (-702, 1, -702);

INSERT INTO project_roles (role_id, project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 'Читатель');
INSERT INTO documents (document_id, project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 'Инструкция');
INSERT INTO permissions (permission_id, document_id, operation_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, (SELECT operation_id FROM operations WHERE name = 'read'));
INSERT INTO role_permissions (role_id, permission_id)
VALUES (-701, -701);
INSERT INTO role_requests (request_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);
INSERT INTO role_assignments (assignment_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);

SELECT count(*) AS project_before_1 FROM projects WHERE project_id = -701;
SELECT count(*) AS membership_before_1 FROM project_members WHERE project_id = -701;

CALL delete_project(-701, -701);

SELECT count(*) AS project_0 FROM projects WHERE project_id = -701;
SELECT count(*) AS memberships_0 FROM project_members WHERE project_id = -701;
SELECT count(*) AS admin_assignments_0 FROM admin_assignments WHERE project_id = -701;
SELECT count(*) AS roles_0 FROM project_roles WHERE role_id = -701;
SELECT count(*) AS documents_0 FROM documents WHERE document_id = -701;
SELECT count(*) AS permissions_0 FROM permissions WHERE permission_id = -701;
SELECT count(*) AS role_permissions_0 FROM role_permissions WHERE role_id = -701;
SELECT count(*) AS requests_0 FROM role_requests WHERE request_id = -701;
SELECT count(*) AS assignments_0 FROM role_assignments WHERE assignment_id = -701;

SELECT count(*) AS employee_1 FROM employees WHERE employee_id = -702;
SELECT count(*) AS other_project_1 FROM projects WHERE project_id = -702;
SELECT count(*) AS other_membership_1 FROM project_members WHERE member_id = -702;
SELECT count(*) AS remaining_admin_assignments_2 FROM admin_assignments WHERE employee_id = -702;
SELECT count(*) AS operation_1 FROM operations WHERE name = 'read';
SELECT count(*) AS grants_3 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'grant';
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -702 AND action = 'revoke' AND project_id = -701 AND actor_employee_id = -701;

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701);

INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-701, 1, -701);

CALL delete_project(-701, -701);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;

CALL delete_project(-799, -799);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект');

CALL delete_project(-701, -701);
CALL delete_project(-701, -701);

ROLLBACK;
