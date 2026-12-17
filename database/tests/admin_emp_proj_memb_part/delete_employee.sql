-- Сначала установить соответствующую функцию и два административных триггера.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно. После ошибки выполнить ROLLBACK.
-- Отрицательные тестовые ID -701, -702, -703 и -799 должны быть свободны.
-- Справочник из schema.sql: admin_role_id 1 = project_admin, 2 = system_admin, 3 = superadmin.
-- SET LOCAL нужен для аудита прямых INSERT при подготовке тестовых назначений.
-- Все изменения откатываются; счётчики identity могут продвинуться.

-- 1. Системный администратор удаляет сотрудника из двух проектов.
-- Ожидаемый SQLSTATE: 00000 (успех).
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

-- До удаления: два участия и одно назначение проектной роли.
SELECT count(*) AS memberships_before_2 FROM project_members WHERE employee_id = -702;
SELECT count(*) AS assignment_before_1 FROM role_assignments WHERE assignment_id = -701;

SELECT delete_employee(-701, -702);

-- Сотрудник и его зависимости удалены; проекты, роль и прежний аудит сохранены.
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

-- 2. Обычный сотрудник не может удалять сотрудников.
-- Ошибка: insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

SELECT delete_employee(-701, -702);

ROLLBACK;

-- 3. Системный администратор не может удалить глобального администратора.
-- Ошибка: insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-702, 2);

SELECT delete_employee(-701, -702);

ROLLBACK;

-- 4. Суперадминистратор может удалить глобального администратора.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 3);

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-702, 2);

SELECT delete_employee(-701, -702);

SELECT count(*) AS employee_0 FROM employees WHERE employee_id = -702;
SELECT count(*) AS grant_1 FROM admin_assignment_audit WHERE employee_id = -702 AND action = 'grant';
SELECT count(*) AS revoke_1 FROM admin_assignment_audit
WHERE employee_id = -702 AND action = 'revoke' AND actor_employee_id = -701;

ROLLBACK;

-- 5. Повторное удаление: первый вызов успешен, второй сообщает об отсутствии сотрудника.
-- Ошибка: no_data_found (P0002).
-- Ожидаемый SQLSTATE: P0002.
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '-701';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-701, 'Тест: автор'), (-702, 'Тест: сотрудник');

INSERT INTO admin_assignments (employee_id, admin_role_id)
VALUES (-701, 2);

SELECT delete_employee(-701, -702);
SELECT delete_employee(-701, -702);

ROLLBACK;
