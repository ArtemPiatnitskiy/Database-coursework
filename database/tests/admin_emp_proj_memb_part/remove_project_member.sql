BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, -701), (-702, -702, -701);

INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-701, 1, -701);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-702, 'Тест: другой проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-703, -702, -702);
INSERT INTO project_roles (role_id, project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, -701, 'Читатель');
INSERT INTO role_requests (request_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -702, -701);
INSERT INTO role_assignments (assignment_id, member_id, role_id) OVERRIDING SYSTEM VALUE
VALUES (-701, -702, -701);

SELECT count(*) AS memberships_before_2 FROM project_members WHERE employee_id = -702;
SELECT count(*) AS assignment_before_1 FROM role_assignments WHERE assignment_id = -701;

CALL remove_project_member(-701, -701, -702);

SELECT count(*) AS membership_0 FROM project_members WHERE member_id = -702;
SELECT count(*) AS requests_0 FROM role_requests WHERE request_id = -701;
SELECT count(*) AS assignments_0 FROM role_assignments WHERE assignment_id = -701;
SELECT count(*) AS employee_1 FROM employees WHERE employee_id = -702;
SELECT count(*) AS other_membership_1 FROM project_members WHERE member_id = -703;
SELECT count(*) AS project_1 FROM projects WHERE project_id = -701;
SELECT count(*) AS role_1 FROM project_roles WHERE role_id = -701;
SELECT count(*) AS admin_revokes_0 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'revoke';

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-702, -702, -701);
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-702, 2, NULL), (-702, 1, -701);

CALL remove_project_member(-701, -701, -702);

SELECT count(*) AS membership_0 FROM project_members WHERE member_id = -702;
SELECT count(*) AS project_admin_0 FROM admin_assignments WHERE employee_id = -702 AND project_id = -701;
SELECT count(*) AS global_admin_1 FROM admin_assignments WHERE employee_id = -702 AND project_id IS NULL;
SELECT count(*) AS employee_1 FROM employees WHERE employee_id = -702;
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

CALL remove_project_member(-701, -701, -701);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект'), (-702, 'Тест: другой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-702, -702, -701);

CALL remove_project_member(-701, -702, -702);

ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-702, -702, -701);

CALL remove_project_member(-701, -701, -702);
CALL remove_project_member(-701, -701, -702);

ROLLBACK;
