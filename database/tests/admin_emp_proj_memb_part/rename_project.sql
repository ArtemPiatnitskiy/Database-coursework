-- Сначала выполнить database/src/functions/projects/rename_project.sql.
-- По исходным данным: сотрудник 1 — superadmin, сотрудник 2 — system_admin.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 3–14 ожидаются ошибки. Счётчик identity аудита при откате не возвращается.

-- 1. Оба глобальных администратора меняют название; повтор того же значения допустим.
-- Названия разных проектов остаются различными.
-- ID проекта, участие и административное назначение сохраняются.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название'),
       (-802, 'Проверка переименования проекта: одинаковое название');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-801, -801, 1, -801);

SELECT rename_project(1, -801, 'Проверка переименования проекта: от суперадминистратора');
SELECT project_id, name FROM projects WHERE project_id = -801;

SELECT rename_project(2, -801, 'Проверка переименования проекта: от системного администратора');
SELECT project_id, name FROM projects WHERE project_id = -801;

SELECT rename_project(2, -801, 'Проверка переименования проекта: от системного администратора');

-- Ожидаются два проекта с разными названиями и ID.
SELECT project_id, name FROM projects
WHERE project_id IN (-801, -802)
ORDER BY project_id;

-- Ожидается одна строка: все три ID равны -801, ссылки сохранились.
SELECT p.project_id, m.member_id, a.admin_assignment_id
FROM projects p
JOIN project_members m USING (project_id)
JOIN admin_assignments a
    ON a.employee_id = m.employee_id AND a.project_id = m.project_id
WHERE p.project_id = -801;

-- Ожидается 1: только grant из подготовки, переименование не меняет административные роли.
SELECT count(*) FROM admin_assignment_audit WHERE project_id = -801;

ROLLBACK;

-- После отката ожидается 0 в обеих проверках.
SELECT count(*) FROM projects WHERE project_id IN (-801, -802);
SELECT count(*) FROM admin_assignment_audit WHERE project_id = -801;

-- 2. Границы длины: 1 символ и 256 кириллических символов допустимы.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: границы длины');

SELECT rename_project(1, -801, 'П');
SELECT char_length(name) AS name_length FROM projects WHERE project_id = -801;

SELECT rename_project(1, -801, repeat('Ж', 256));
SELECT char_length(name) AS name_length FROM projects WHERE project_id = -801;

-- Ожидаемые длины в двух результатах: 1 и 256.
ROLLBACK;

-- 3. Проектный администратор не может переименовать даже свой проект: правило API04.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: проектный администратор');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: свой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-801, -801, 1, -801);

SELECT rename_project(-801, -801, 'Проверка переименования проекта: запрещённое изменение');

ROLLBACK;

-- 4. Обычный участник не может переименовать свой проект.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: обычный участник');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: проект обычного участника');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-801, -801, -801);

SELECT rename_project(-801, -801, 'Проверка переименования проекта: запрещённое изменение');

ROLLBACK;

-- 5. Неизвестный автор: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: неизвестный автор');

SELECT rename_project(-999999, -801, 'Проверка переименования проекта: новое название');

ROLLBACK;

-- 6. Автор NULL: ошибка о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: автор NULL');

SELECT rename_project(NULL, -801, 'Проверка переименования проекта: новое название');

ROLLBACK;

-- 7. Неизвестный проект: ожидается «Проект -999999 не найден».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;

SELECT rename_project(1, -999999, 'Проверка переименования проекта: неизвестный проект');

ROLLBACK;

-- 8. ID проекта NULL: ожидается «Проект <NULL> не найден».
-- Ожидаемый SQLSTATE: P0002.
BEGIN;

SELECT rename_project(1, NULL, 'Проверка переименования проекта: проект NULL');

ROLLBACK;

-- 9. Пустое название: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: пустое значение');

SELECT rename_project(1, -801, '');

ROLLBACK;

-- 10. Название из пробелов: прямой вызов БД допускает значение; API его отклоняет.
-- Ожидаемый SQLSTATE: 00000.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: пробелы');

SELECT rename_project(1, -801, '   ');

ROLLBACK;

-- 11. Название NULL: ошибка NOT NULL для name.
-- Ожидаемый SQLSTATE: 23502.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: название NULL');

SELECT rename_project(1, -801, NULL);

ROLLBACK;

-- 12. Название длиной 257 символов: ошибка ограничения varchar(256).
-- Ожидаемый SQLSTATE: 22001.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: превышение длины');

SELECT rename_project(1, -801, repeat('Ж', 257));

ROLLBACK;

-- 13. Успешное переименование, затем ошибка: откатывается вся транзакция.
-- Ожидаемый SQLSTATE: 23514.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название');

SELECT rename_project(1, -801, 'Проверка переименования проекта: успешное изменение до ошибки');

-- До ошибки видна строка с новым названием.
SELECT project_id, name FROM projects WHERE project_id = -801;

SELECT rename_project(1, -801, '');

ROLLBACK;

-- После отката ожидается 0: отменились и подготовка, и успешное переименование.
SELECT count(*) FROM projects WHERE project_id = -801;

-- 14. Название уже занято другим проектом: ошибка UNIQUE projects_name_unique.
-- Ожидаемый SQLSTATE: 23505.
BEGIN;

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-801, 'Проверка переименования проекта: исходное название'),
       (-802, 'Проверка переименования проекта: занятое название');

SELECT rename_project(1, -801, 'Проверка переименования проекта: занятое название');

ROLLBACK;

-- После отката ожидается 0: обе тестовые строки удалены откатом.
SELECT count(*) FROM projects WHERE project_id IN (-801, -802);
