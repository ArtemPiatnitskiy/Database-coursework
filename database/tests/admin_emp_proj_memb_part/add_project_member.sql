-- Сначала выполнить database/src/administration/functions/members/add_project_member.sql.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 3–11 ожидаются ошибки. Счётчики identity при откате не возвращаются.

-- 1. Глобальные администраторы добавляют участников, не состоя в этих проектах.
-- Один сотрудник может участвовать в двух проектах; системный администратор может добавить себя.
-- Ожидаются четыре новых участия и отсутствие выданных административных ролей и их аудита.
-- Ожидаемый SQLSTATE: 00000 (успех).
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

-- После отката ожидается 0 во всех трёх проверках.
SELECT count(*) FROM employees WHERE employee_id IN (-301, -302);
SELECT count(*) FROM projects WHERE project_id IN (-301, -302);
SELECT count(*) FROM project_members WHERE project_id IN (-301, -302);

-- 2. Проектный администратор добавляет участника в свой проект.
-- Ожидается одно созданное участие сотрудника -302 в проекте -301.
-- Ожидаемый результат: (успех).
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

-- 3. Проектный администратор добавляет в чужой проект: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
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

-- 4. Обычный участник своего проекта не может добавлять других участников.
-- Ожидаемый SQLSTATE: 42501.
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

-- 5. Неизвестный автор: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный автор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный автор');

SELECT add_project_member(-999999, -301, -301);

ROLLBACK;

-- 6. Автор NULL: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: автор NULL');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: автор NULL');

SELECT add_project_member(NULL, -301, -301);

ROLLBACK;

-- 7. Неизвестный сотрудник: ошибка FK project_members_employees_fk.
-- Ожидаемый SQLSTATE: 23503.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный сотрудник');

SELECT add_project_member(1, -999999, -301);

ROLLBACK;

-- 8. Неизвестный проект: ошибка FK project_members_project_fk.
-- Ожидаемый SQLSTATE: 23503.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: неизвестный проект');

SELECT add_project_member(1, -301, -999999);

ROLLBACK;

-- 9. Повторное участие: ошибка UNIQUE projects_members_pair.
-- Первая вставка успешна; ROLLBACK отменяет и её, и подготовленные данные.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: повторное добавление');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: повторное добавление');

SELECT add_project_member(1, -301, -301);

-- Перед ошибкой ожидается 1.
SELECT count(*) FROM project_members WHERE employee_id = -301 AND project_id = -301;

SELECT add_project_member(1, -301, -301);

ROLLBACK;

-- После отката ожидается 0 во всех трёх проверках.
SELECT count(*) FROM employees WHERE employee_id = -301;
SELECT count(*) FROM projects WHERE project_id = -301;
SELECT count(*) FROM project_members WHERE employee_id = -301 OR project_id = -301;

-- 10. Сотрудник NULL: ошибка NOT NULL для employee_id.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: сотрудник NULL');

SELECT add_project_member(1, NULL, -301);

ROLLBACK;

-- 11. Проект NULL: ошибка NOT NULL для project_id.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-301, 'Проверка участия: проект NULL');

SELECT add_project_member(1, -301, NULL);

ROLLBACK;
