-- Контрольный набор истории: выполнять в отдельном подключении внутри
-- BEGIN / ROLLBACK. Все таблицы временные, public не изменяется.
-- INCLUDING CONSTRAINTS копирует проверки, но не внешние ключи / identity.
CREATE TEMP TABLE employees
    (LIKE public.employees INCLUDING CONSTRAINTS);
CREATE TEMP TABLE project_roles
    (LIKE public.project_roles INCLUDING CONSTRAINTS);
CREATE TEMP TABLE role_assignment_audit
    (LIKE public.role_assignment_audit INCLUDING CONSTRAINTS);

INSERT INTO employees(employee_id, full_name) VALUES
    (1, 'Test actor'), (8, 'Test recipient'), (9, 'Other recipient');
INSERT INTO project_roles(role_id, project_id, name) VALUES
    (10, 1, 'Test role');

-- 1: все справочные строки существуют.
-- 2: автор 99 уже отсутствует.
-- 3: получатель 88 уже отсутствует.
-- 4: роль 77 уже отсутствует.
-- 5: другой получатель, для проверки области фильтрации.
-- 6: событие за пределами проверочного декабря.
INSERT INTO role_assignment_audit
    (audit_id, changed_at, actor_employee_id, action, employee_id,
     role_id, basis_request_id, basis)
VALUES
    (1, '2026-12-05 12:00:00+03', 1, 'grant', 8, 10, 101, 'Normal grant'),
    (2, '2026-12-06 12:00:00+03', 99, 'revoke', 8, 10, NULL, 'Missing actor'),
    (3, '2026-12-07 12:00:00+03', 1, 'revoke', 88, 10, NULL, 'Missing recipient'),
    (4, '2026-12-08 12:00:00+03', 1, 'revoke', 8, 77, NULL, 'Missing role'),
    (5, '2026-12-09 12:00:00+03', 1, 'grant', 9, 10, 102, 'Other recipient'),
    (6, '2027-01-05 12:00:00+03', 1, 'grant', 8, 10, 103, 'Outside period');
