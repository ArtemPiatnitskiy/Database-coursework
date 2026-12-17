CREATE TEMP TABLE seed_documents ON COMMIT DROP AS
SELECT row_number() OVER (ORDER BY p.project_id, n) AS document_id, p.project_id, n AS position
FROM seed_projects p CROSS JOIN LATERAL generate_series(1, p.document_count) n;

INSERT INTO documents (document_id, project_id, name, content) OVERRIDING SYSTEM VALUE
SELECT document_id, project_id,
       (ARRAY['Техническое задание','План работ','Протокол встречи','Инструкция',
              'Архитектурное решение','План испытаний','Отчёт','Регламент'])[1 + (position - 1) % 8]
       || ' №' || position,
       repeat('Проект ' || project_id || '. Материал для совместной работы команды. ', 10 + position % 20)
FROM seed_documents ORDER BY document_id;

INSERT INTO permissions (permission_id, document_id, operation_id) OVERRIDING SYSTEM VALUE
SELECT (d.document_id - 1) * 2 + o.operation_id, d.document_id, o.operation_id
FROM documents d CROSS JOIN operations o ORDER BY d.document_id, o.operation_id;

INSERT INTO project_roles (role_id, project_id, name) OVERRIDING SYSTEM VALUE
SELECT (p.project_id - 1) * 3 + slot, p.project_id,
       (ARRAY['Читатель','Редактор','Руководитель проекта'])[slot]
FROM seed_projects p CROSS JOIN generate_series(1, 3) slot
WHERE p.member_count > 0 ORDER BY p.project_id, slot;

INSERT INTO project_roles (role_id, project_id, name) OVERRIDING SYSTEM VALUE
SELECT config.project_count * 3 + 1,
       (SELECT max(project_id) FROM seed_projects WHERE member_count > 0), 'Резервная роль'
FROM seed_config config;

-- Читатель: read всех документов. Редактор: read всех и edit первой половины.
-- Руководитель: read и edit всех документов.
INSERT INTO role_permissions (role_id, permission_id)
SELECT r.role_id, permission.permission_id
FROM project_roles r JOIN seed_documents d USING (project_id)
JOIN permissions permission USING (document_id) JOIN operations operation USING (operation_id)
JOIN seed_projects p USING (project_id) CROSS JOIN seed_config config
WHERE r.role_id <> config.project_count * 3 + 1 AND (
    operation.name = 'read'
    OR r.role_id % 3 = 0
    OR (r.role_id % 3 = 2 AND d.position <= p.document_count / 2)
)
ORDER BY r.role_id, permission.permission_id;

-- Проектные функции пока отсутствуют: их журналы наполняются синтетически.
INSERT INTO role_permission_audit (changed_at, actor_employee_id, action, role_id, document_id, operation_id, basis)
SELECT period.starts_at + interval '1 day 8 hours', 2, 'grant',
       rp.role_id, p.document_id, p.operation_id, 'Первоначальный состав роли'
FROM role_permissions rp JOIN permissions p USING (permission_id) CROSS JOIN seed_period period
ORDER BY rp.role_id, rp.permission_id;

-- В прошлом редактор мог редактировать последний документ, затем это право отозвали.
INSERT INTO role_permission_audit (changed_at, actor_employee_id, action, role_id, document_id, operation_id, basis)
SELECT period.starts_at + event.delay, 2, event.action,
       (p.project_id - 1) * 3 + 2, d.document_id, operation.operation_id, event.basis
FROM seed_projects p JOIN seed_documents d ON d.project_id = p.project_id AND d.position = p.document_count
CROSS JOIN operations operation CROSS JOIN seed_period period
CROSS JOIN (VALUES
    ('grant', interval '1 year 14 days 9 hours', 'Временная работа с дополнительным документом'),
    ('revoke', interval '2 years 1 month 14 days 17 hours', 'Дополнительная работа завершена')
) event(action, delay, basis)
WHERE operation.name = 'edit'
ORDER BY event.delay, p.project_id;
