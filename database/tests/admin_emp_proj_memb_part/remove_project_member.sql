-- Сначала установить соответствующую функцию и два административных триггера.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно. После ошибки выполнить ROLLBACK.
-- Отрицательные тестовые ID -701, -702, -703 и -799 должны быть свободны.
-- Справочник из schema.sql: admin_role_id 1 = project_admin, 2 = system_admin, 3 = superadmin.
-- SET LOCAL нужен для аудита прямых INSERT при подготовке тестовых назначений.
-- Все изменения откатываются; счётчики identity могут продвинуться.

-- Аудит проектных назначений пока не реализован.

-- 1. Администратор проекта исключает обычного участника с проектной ролью.
-- Ожидаемый SQLSTATE: 00000 (успех).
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

SELECT remove_project_member(-701, -701, -702);

-- Удалено только это участие и его заявки/назначения.
SELECT count(*) AS membership_0 FROM project_members WHERE member_id = -702;
SELECT count(*) AS requests_0 FROM role_requests WHERE request_id = -701;
SELECT count(*) AS assignments_0 FROM role_assignments WHERE assignment_id = -701;
SELECT count(*) AS employee_1 FROM employees WHERE employee_id = -702;
SELECT count(*) AS other_membership_1 FROM project_members WHERE member_id = -703;
SELECT count(*) AS project_1 FROM projects WHERE project_id = -701;
SELECT count(*) AS role_1 FROM project_roles WHERE role_id = -701;
SELECT count(*) AS admin_revokes_0 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'revoke';

ROLLBACK;

-- 2. Системный администратор исключает администратора проекта; глобальная роль остаётся.
-- Ожидаемый SQLSTATE: 00000 (успех).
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

SELECT remove_project_member(-701, -701, -702);

SELECT count(*) AS membership_0 FROM project_members WHERE member_id = -702;
SELECT count(*) AS project_admin_0 FROM admin_assignments WHERE employee_id = -702 AND project_id = -701;
SELECT count(*) AS global_admin_1 FROM admin_assignments WHERE employee_id = -702 AND project_id IS NULL;
SELECT count(*) AS employee_1 FROM employees WHERE employee_id = -702;
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -702 AND action = 'revoke' AND project_id = -701 AND actor_employee_id = -701;

ROLLBACK;

-- 3. Администратор проекта не может исключить самого себя.
-- Ошибка: insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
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

SELECT remove_project_member(-701, -701, -701);

ROLLBACK;

-- 4. Участие существует, но относится к другому проекту.
-- Ошибка: no_data_found (P0002).
-- Ожидаемый SQLSTATE: P0002.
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

SELECT remove_project_member(-701, -702, -702);

ROLLBACK;

-- 5. Повторное исключение: первый вызов успешен, второй сообщает об отсутствии участия.
-- Ошибка: no_data_found (P0002).
-- Ожидаемый SQLSTATE: P0002.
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

SELECT remove_project_member(-701, -701, -702);
SELECT remove_project_member(-701, -701, -702);

ROLLBACK;
