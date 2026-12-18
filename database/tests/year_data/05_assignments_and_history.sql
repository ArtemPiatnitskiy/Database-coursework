CREATE TEMP TABLE seed_direct_assignments ON COMMIT DROP AS
SELECT m.member_id, m.employee_id, (m.project_id - 1) * 3 + 1 AS role_id,
       period.starts_at + interval '2 days 9 hours' AS issued_at,
       NULL::timestamptz AS revoked_at, 2::bigint AS actor_employee_id
FROM seed_members m CROSS JOIN seed_period period
UNION ALL
SELECT m.member_id, m.employee_id, (m.project_id - 1) * 3 + 3,
       period.starts_at + interval '2 days 10 hours', NULL::timestamptz, 3
FROM seed_admins admin JOIN seed_members m USING (employee_id, project_id) CROSS JOIN seed_period period;

-- Только текущие назначения: прямые выдачи и ещё не отозванные согласования.
WITH current_assignments AS (
    SELECT member_id, role_id, issued_at AS assigned_at, NULL::bigint AS source_request_id
    FROM seed_direct_assignments
    UNION ALL
    SELECT member_id, role_id, decided_at, request_id
    FROM seed_requests WHERE status = 'approved' AND revoked_at IS NULL
)
INSERT INTO role_assignments (assignment_id, member_id, role_id, assigned_at, source_request_id)
OVERRIDING SYSTEM VALUE
SELECT row_number() OVER (ORDER BY member_id, role_id), member_id, role_id, assigned_at, source_request_id
FROM current_assignments ORDER BY member_id, role_id;

INSERT INTO role_assignment_audit (changed_at, actor_employee_id, action, employee_id, role_id, basis)
SELECT issued_at, actor_employee_id, 'grant', employee_id, role_id, 'Прямая выдача для работы в проекте'
FROM seed_direct_assignments ORDER BY member_id, role_id;

INSERT INTO role_assignment_audit (
    changed_at, actor_employee_id, action, employee_id, role_id, basis_request_id, basis
)
SELECT r.decided_at, r.decided_by_employee_id, 'grant', m.employee_id, r.role_id, r.request_id,
       'Согласована заявка №' || r.request_id
FROM role_requests r JOIN seed_members m USING (member_id)
WHERE r.status = 'approved' ORDER BY r.request_id;

INSERT INTO role_assignment_audit (changed_at, actor_employee_id, action, employee_id, role_id, basis)
SELECT revoked_at, 2, 'revoke', employee_id, role_id, 'Задача завершена, роль отозвана администратором'
FROM seed_requests WHERE revoked_at IS NOT NULL ORDER BY request_id;

-- После явной загрузки ID следующий номер должен идти после максимального.
SELECT setval(pg_get_serial_sequence('employees', 'employee_id'), (SELECT max(employee_id) FROM employees));
SELECT setval(pg_get_serial_sequence('projects', 'project_id'), (SELECT max(project_id) FROM projects));
SELECT setval(pg_get_serial_sequence('project_members', 'member_id'), (SELECT max(member_id) FROM project_members));
SELECT setval(pg_get_serial_sequence('admin_roles', 'admin_role_id'), (SELECT max(admin_role_id) FROM admin_roles));
SELECT setval(pg_get_serial_sequence('documents', 'document_id'), (SELECT max(document_id) FROM documents));
SELECT setval(pg_get_serial_sequence('operations', 'operation_id'), (SELECT max(operation_id) FROM operations));
SELECT setval(pg_get_serial_sequence('permissions', 'permission_id'), (SELECT max(permission_id) FROM permissions));
SELECT setval(pg_get_serial_sequence('project_roles', 'role_id'), (SELECT max(role_id) FROM project_roles));
SELECT setval(pg_get_serial_sequence('role_requests', 'request_id'), (SELECT max(request_id) FROM role_requests));
SELECT setval(pg_get_serial_sequence('role_assignments', 'assignment_id'), (SELECT max(assignment_id) FROM role_assignments));
SELECT setval(pg_get_serial_sequence('role_assignment_audit', 'audit_id'), (SELECT max(audit_id) FROM role_assignment_audit));
SELECT setval(pg_get_serial_sequence('role_permission_audit', 'audit_id'), (SELECT max(audit_id) FROM role_permission_audit));
SELECT setval(pg_get_serial_sequence('admin_assignment_audit', 'audit_id'), (SELECT max(audit_id) FROM admin_assignment_audit));

-- Удалённое административное назначение тоже занимало номер.
SELECT setval(pg_get_serial_sequence('admin_assignments', 'admin_assignment_id'),
    (SELECT max(admin_assignment_id) FROM admin_assignment_audit));

-- Только метки времени: сами административные события создал настоящий триггер.
UPDATE admin_assignments a SET assigned_at = s.issued_at
FROM seed_admin_lifecycle s WHERE s.assignment_id = a.admin_assignment_id;

UPDATE admin_assignment_audit a
SET changed_at = CASE WHEN a.action = 'grant' THEN s.issued_at ELSE s.revoked_at END,
    assignment_state = jsonb_set(a.assignment_state, '{assigned_at}', to_jsonb(s.issued_at))
FROM seed_admin_lifecycle s WHERE s.assignment_id = a.admin_assignment_id;

ANALYZE;
