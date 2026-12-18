-- Сначала выполнить все SQL-файлы из предметных подпапок database/src/administration/queries.
-- Каждый блок BEGIN ... ROLLBACK выполнять отдельно; после ошибки выполнить ROLLBACK.
-- В случаях 2–14 ожидается insufficient_privilege (42501). Счётчик identity аудита при откате не возвращается.
-- В начальном наборе сотрудник 1 — superadmin, сотрудник 120 не имеет административных ролей.

-- 1. Контрольные проекты:
-- -901: 3 участника, 2 проектных администратора, соотношение 1.50.
-- -902: 1 участник, 0 проектных администраторов, соотношение NULL.
-- -903: 0 участников и администраторов, соотношение NULL.
-- Системный администратор и суперадминистратор видят все три проекта.
-- Ожидаемый SQLSTATE: 00000 (успех).
BEGIN;
SET LOCAL app.actor_employee_id = '1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: суперадминистратор'),
       (-902, 'Проверка запросов: системный администратор'),
       (-903, 'Проверка запросов: первый проектный администратор'),
       (-904, 'Проверка запросов: второй проектный администратор'),
       (-905, 'Проверка запросов: участник первого проекта'),
       (-906, 'Проверка запросов: участник второго проекта'),
       (-907, 'Проверка запросов: удаляемый получатель');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: с проектными администраторами'),
       (-902, 'Проверка запросов: без проектных администраторов'),
       (-903, 'Проверка запросов: пустой проект');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-901, -903, -901), (-902, -904, -901),
       (-903, -905, -901), (-904, -906, -902);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-901, -901, 3, NULL), (-902, -902, 2, NULL),
       (-903, -903, 1, -901), (-904, -904, 1, -901);

-- Суперадминистратору видны четыре контрольных назначения, включая два глобальных.
SELECT employee_id, admin_role_code, project_id
FROM get_admin_assignments(-901)
WHERE employee_id BETWEEN -907 AND -901
ORDER BY employee_id;

-- Системному администратору также видны четыре контрольных назначения.
SELECT count(*) AS assignments_4 FROM get_admin_assignments(-902)
WHERE employee_id BETWEEN -907 AND -901;

-- Обоим глобальным администраторам видны четыре контрольных события grant.
SELECT actor_employee_id, action, employee_id, admin_role_code, project_id
FROM get_admin_assignment_history(-901)
WHERE employee_id BETWEEN -907 AND -901
ORDER BY audit_id;

SELECT count(*) AS grants_4 FROM get_admin_assignment_history(-902)
WHERE employee_id BETWEEN -907 AND -901;

-- Полный отчёт: ожидаются три строки с показателями из начала сценария.
-- Раздельные агрегаты должны дать именно 3 участника и 2 администратора проекта -901.
SELECT project_id, project_name, member_count, project_admin_count, members_per_project_admin
FROM get_project_administration_report(-901)
WHERE project_id IN (-901, -902, -903)
ORDER BY project_id;

-- Системному администратору также доступны все три контрольных проекта.
SELECT count(*) AS projects_3 FROM get_project_administration_report(-902)
WHERE project_id IN (-901, -902, -903);

-- История сохраняется после удаления получателя и автора событий.
SET LOCAL app.actor_employee_id = '-901';

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-905, -907, 2, NULL);

DELETE FROM employees WHERE employee_id = -907;

SET LOCAL app.actor_employee_id = '1';
DELETE FROM employees WHERE employee_id = -901;

-- Ожидаются grant и revoke с actor_employee_id=-901, employee_id=-907.
-- Оба признака отсутствия ФИО должны быть true: исторические ID сохранились.
SELECT actor_employee_id, actor_full_name IS NULL AS author_deleted,
       action, employee_id, full_name IS NULL AS recipient_deleted
FROM get_admin_assignment_history(-902)
WHERE employee_id = -907
ORDER BY audit_id;

-- История удалённого проекта также доступна глобальному администратору.
SET LOCAL app.actor_employee_id = '-902';
DELETE FROM projects WHERE project_id = -901;

-- Ожидаются два grant и два revoke; project_id=-901, project_deleted=true во всех строках.
SELECT action, employee_id, project_id, project_name IS NULL AS project_deleted
FROM get_admin_assignment_history(-902)
WHERE project_id = -901
ORDER BY audit_id;

-- После удаления проекта его действующих назначений нет: ожидается 0.
SELECT count(*) AS assignments_0 FROM get_admin_assignments(-902) WHERE project_id = -901;

ROLLBACK;

-- После отката ожидается 0 во всех трёх проверках.
SELECT count(*) FROM employees WHERE employee_id BETWEEN -907 AND -901;
SELECT count(*) FROM projects WHERE project_id IN (-901, -902, -903);
SELECT count(*) FROM admin_assignment_audit
WHERE employee_id BETWEEN -907 AND -901 OR project_id IN (-901, -902, -903);

-- 2–4. Обычный сотрудник не может читать административные назначения, историю и отчёт.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignments(120);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignment_history(120);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_project_administration_report(120);
ROLLBACK;

-- 5–7. Неизвестный автор также получает ошибку о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignments(-999999);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignment_history(-999999);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_project_administration_report(-999999);
ROLLBACK;

-- 8–10. Автор NULL получает ошибку о недостатке полномочий.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignments(NULL);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_admin_assignment_history(NULL);
ROLLBACK;

-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SELECT * FROM get_project_administration_report(NULL);
ROLLBACK;

-- 11. После отзыва глобальной роли история недоступна даже при сохранённой проектной роли.
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-901';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: суперадминистратор'),
       (-902, 'Проверка запросов: бывший системный администратор');
INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id)
OVERRIDING SYSTEM VALUE
VALUES (-901, -901, 3), (-902, -902, 2);

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-901, -902, -901);
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-902, 1, -901);

CALL revoke_admin_role(-901, -902);
SELECT count(*) AS project_admin_1 FROM admin_assignments WHERE employee_id = -902 AND project_id = -901;
SELECT count(*) AS grants_2 FROM admin_assignment_audit WHERE employee_id = -902 AND action = 'grant';
SELECT count(*) AS revoke_1 FROM admin_assignment_audit WHERE employee_id = -902 AND action = 'revoke';

-- Ошибка, хотя записи о выдаче и отзыве остались в истории.
SELECT * FROM get_admin_assignment_history(-902);

ROLLBACK;

-- 12. Администратору своего проекта недоступна функция get_admin_assignments.
-- Ожидается insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-901';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: администратор проекта');
INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: свой проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-901, -901, -901);
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-901, 1, -901);

SELECT * FROM get_admin_assignments(-901);

ROLLBACK;

-- 13. Администратору своего проекта недоступна функция get_admin_assignment_history.
-- Ожидается insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-901';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: администратор проекта');
INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: свой проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-901, -901, -901);
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-901, 1, -901);

SELECT * FROM get_admin_assignment_history(-901);

ROLLBACK;

-- 14. Администратору своего проекта недоступна функция get_project_administration_report.
-- Ожидается insufficient_privilege (42501).
-- Ожидаемый SQLSTATE: 42501.
BEGIN;
SET LOCAL app.actor_employee_id = '-901';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: администратор проекта');
INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-901, 'Проверка запросов: свой проект');
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-901, -901, -901);
INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
VALUES (-901, 1, -901);

SELECT * FROM get_project_administration_report(-901);

ROLLBACK;
