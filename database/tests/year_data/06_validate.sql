CREATE TEMP TABLE seed_checks (name text, passed boolean) ON COMMIT DROP;

CREATE TEMP TABLE seed_expected_counts ON COMMIT DROP AS
SELECT 'employees' AS table_name, employee_count::bigint AS expected FROM seed_config
UNION ALL SELECT 'projects', project_count FROM seed_config
UNION ALL SELECT 'project_members', sum(member_count) FROM seed_projects
UNION ALL SELECT 'admin_roles', 3
UNION ALL SELECT 'admin_assignments', 3 + sum(admin_count) FROM seed_projects
UNION ALL SELECT 'admin_assignment_audit', count(*) + count(revoked_at) FROM seed_admin_lifecycle
UNION ALL SELECT 'documents', sum(document_count) FROM seed_projects
UNION ALL SELECT 'operations', 2
UNION ALL SELECT 'permissions', 2 * sum(document_count) FROM seed_projects
UNION ALL SELECT 'project_roles', 3 * count(*) + 1 FROM seed_projects WHERE member_count > 0
UNION ALL
SELECT 'role_permissions',
       sum(4 * document_count + document_count / 2)
FROM seed_projects
UNION ALL SELECT 'role_requests', sum(member_count) * (SELECT years FROM seed_config) FROM seed_projects
UNION ALL
SELECT 'role_assignments',
       (SELECT count(*) FROM seed_direct_assignments WHERE revoked_at IS NULL)
       + (SELECT count(*) FROM seed_requests WHERE status = 'approved' AND revoked_at IS NULL)
UNION ALL
SELECT 'role_assignment_audit',
       (SELECT count(*) + count(revoked_at) FROM seed_direct_assignments)
       + (SELECT count(*) + count(revoked_at) FROM seed_requests WHERE status = 'approved')
UNION ALL
SELECT 'role_permission_audit',
       sum(4 * document_count + document_count / 2)
       + 2 * count(*) FILTER (WHERE member_count > 0)
FROM seed_projects;

DO $$
DECLARE
    item record;
    actual bigint;
BEGIN
    FOR item IN SELECT * FROM seed_expected_counts ORDER BY table_name LOOP
        EXECUTE format('SELECT count(*) FROM %I', item.table_name) INTO actual;
        INSERT INTO seed_checks VALUES ('Количество строк ' || item.table_name, actual = item.expected);
    END LOOP;
END;
$$;

INSERT INTO seed_checks VALUES
    ('Ожидающие заявки соответствуют профилю',
        (SELECT count(*) FROM role_requests WHERE status = 'pending') =
        (SELECT count(*) FROM seed_requests WHERE status = 'pending')),
    ('Одобренные заявки соответствуют сценарию',
        (SELECT count(*) FROM role_requests WHERE status = 'approved') =
        (SELECT count(*) FROM seed_requests WHERE status = 'approved')),
    ('Отклонённые заявки соответствуют сценарию',
        (SELECT count(*) FROM role_requests WHERE status = 'rejected') =
        (SELECT count(*) FROM seed_requests WHERE status = 'rejected'));

INSERT INTO seed_checks
SELECT 'Распределение участников по проектам', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM seed_projects expected
    LEFT JOIN project_members m USING (project_id)
    GROUP BY expected.project_id, expected.member_count
    HAVING count(m.member_id) <> expected.member_count
) invalid_rows)
UNION ALL
SELECT 'Проект состава роли совпадает с проектом документа', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM role_permissions rp
    JOIN project_roles r USING (role_id) JOIN permissions p USING (permission_id)
    JOIN documents d USING (document_id) WHERE r.project_id <> d.project_id
) invalid_rows)
UNION ALL
SELECT 'Заявки и назначения не связывают разные проекты', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM (
        SELECT member_id, role_id FROM role_requests
        UNION ALL SELECT member_id, role_id FROM role_assignments
    ) links JOIN project_members m USING (member_id) JOIN project_roles r USING (role_id)
    WHERE m.project_id <> r.project_id
) invalid_rows)
UNION ALL
SELECT 'Решение принято действовавшим администратором нужной области', (SELECT count(*) = 0 FROM (
    SELECT request_id FROM role_requests WHERE status <> 'pending'
    EXCEPT
    SELECT r.request_id FROM role_requests r JOIN project_members m USING (member_id)
    JOIN seed_admin_lifecycle a ON a.employee_id = r.decided_by_employee_id
        AND (a.project_id IS NULL OR a.project_id = m.project_id)
        AND a.issued_at <= r.decided_at AND (a.revoked_at IS NULL OR r.decided_at < a.revoked_at)
    WHERE r.status <> 'pending'
) invalid_rows)
UNION ALL
SELECT 'Имена авторов решений соответствуют сотрудникам', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM role_requests r LEFT JOIN employees e ON e.employee_id = r.decided_by_employee_id
    WHERE r.status <> 'pending' AND (e.employee_id IS NULL OR e.full_name IS DISTINCT FROM r.decided_by_name)
) invalid_rows)
UNION ALL
SELECT 'Источник назначения соответствует одобренной заявке', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM role_assignments a JOIN role_requests r ON r.request_id = a.source_request_id
    WHERE r.status <> 'approved' OR a.member_id <> r.member_id OR a.role_id <> r.role_id
       OR a.assigned_at <> r.decided_at
) invalid_rows)
UNION ALL
SELECT 'Одобренная заявка имеет ровно одно событие выдачи', (SELECT count(*) = 0 FROM (
    SELECT request_id FROM role_requests WHERE status = 'approved'
    EXCEPT
    SELECT basis_request_id FROM role_assignment_audit
    WHERE action = 'grant' AND basis_request_id IS NOT NULL
    GROUP BY basis_request_id HAVING count(*) = 1
) invalid_rows)
UNION ALL
SELECT 'История выдачи по заявке соответствует её решению', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM role_assignment_audit a
    JOIN role_requests r ON r.request_id = a.basis_request_id
    JOIN project_members m USING (member_id)
    WHERE r.status <> 'approved' OR a.employee_id <> m.employee_id OR a.role_id <> r.role_id
       OR a.changed_at <> r.decided_at OR a.actor_employee_id <> r.decided_by_employee_id
) invalid_rows)
UNION ALL
SELECT 'Ожидающие заявки не выдали запрошенную роль', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM role_requests r JOIN role_assignments a USING (member_id, role_id)
    WHERE r.status = 'pending'
) invalid_rows)
UNION ALL
SELECT 'После отзыва одобренные заявки сохранены', EXISTS (
    SELECT 1 FROM role_requests r WHERE r.status = 'approved'
    AND NOT EXISTS (SELECT 1 FROM role_assignments a WHERE a.source_request_id = r.request_id)
)
UNION ALL
SELECT 'Представления возвращают все текущие строки',
    (SELECT count(*) FROM v_project_members_display) = (SELECT count(*) FROM project_members)
    AND (SELECT count(*) FROM v_admin_assignments_display) = (SELECT count(*) FROM admin_assignments)
UNION ALL
SELECT 'История охватывает пять лет',
    (SELECT count(DISTINCT extract(year FROM submitted_at)) FROM role_requests) = (SELECT years FROM seed_config)
UNION ALL
SELECT 'Есть сотрудники без участия, пустые проекты и пустая роль',
    EXISTS (SELECT 1 FROM employees e WHERE NOT EXISTS (
        SELECT 1 FROM project_members m WHERE m.employee_id = e.employee_id))
    AND EXISTS (SELECT 1 FROM seed_projects WHERE member_count = 0)
    AND EXISTS (SELECT 1 FROM project_roles r WHERE NOT EXISTS (
        SELECT 1 FROM role_permissions rp WHERE rp.role_id = r.role_id));

WITH latest AS (
    SELECT DISTINCT ON (employee_id, role_id) employee_id, role_id, action, changed_at
    FROM role_assignment_audit ORDER BY employee_id, role_id, changed_at DESC, audit_id DESC
), expected AS (
    SELECT * FROM latest WHERE action = 'grant'
), actual AS (
    SELECT m.employee_id, a.role_id, a.assigned_at
    FROM role_assignments a JOIN project_members m USING (member_id)
)
INSERT INTO seed_checks
SELECT 'Текущие проектные назначения совпадают с последними событиями', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM expected e FULL JOIN actual a USING (employee_id, role_id)
    WHERE e.employee_id IS NULL OR a.employee_id IS NULL OR a.assigned_at <> e.changed_at
) invalid_rows);

WITH ordered AS (
    SELECT action, lag(action) OVER (
        PARTITION BY employee_id, role_id ORDER BY changed_at, audit_id
    ) AS previous_action
    FROM role_assignment_audit
)
INSERT INTO seed_checks
SELECT 'Выдачи и отзывы чередуются, история начинается с выдачи', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM ordered
    WHERE (previous_action IS NULL AND action <> 'grant') OR action = previous_action
) invalid_rows);

WITH latest AS (
    SELECT DISTINCT ON (role_id, document_id, operation_id) role_id, document_id, operation_id, action
    FROM role_permission_audit
    ORDER BY role_id, document_id, operation_id, changed_at DESC, audit_id DESC
), expected AS (
    SELECT role_id, document_id, operation_id FROM latest WHERE action = 'grant'
), actual AS (
    SELECT rp.role_id, p.document_id, p.operation_id FROM role_permissions rp JOIN permissions p USING (permission_id)
)
INSERT INTO seed_checks
SELECT 'Текущий состав ролей совпадает с историей', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM expected e FULL JOIN actual a USING (role_id, document_id, operation_id)
    WHERE e.role_id IS NULL OR a.role_id IS NULL
) invalid_rows);

WITH latest AS (
    SELECT DISTINCT ON (admin_assignment_id) admin_assignment_id, action
    FROM admin_assignment_audit ORDER BY admin_assignment_id, changed_at DESC, audit_id DESC
)
INSERT INTO seed_checks
SELECT 'Административные назначения совпадают с историей', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM (SELECT * FROM latest WHERE action = 'grant') e
    FULL JOIN admin_assignments a USING (admin_assignment_id)
    WHERE e.admin_assignment_id IS NULL OR a.admin_assignment_id IS NULL
) invalid_rows);

WITH ordered AS (
    SELECT action, changed_at, lag(action) OVER history AS previous_action,
           lag(changed_at) OVER history AS previous_time
    FROM admin_assignment_audit
    WINDOW history AS (PARTITION BY employee_id, project_id ORDER BY changed_at, audit_id)
)
INSERT INTO seed_checks
SELECT 'Административные выдачи и отзывы чередуются', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM ordered
    WHERE (previous_action IS NULL AND action <> 'grant') OR action = previous_action
       OR (previous_time IS NOT NULL AND changed_at <= previous_time)
) invalid_rows);

WITH times AS (
    SELECT submitted_at AS happened_at FROM role_requests
    UNION ALL SELECT decided_at FROM role_requests WHERE decided_at IS NOT NULL
    UNION ALL SELECT assigned_at FROM role_assignments
    UNION ALL SELECT assigned_at FROM admin_assignments
    UNION ALL SELECT changed_at FROM role_assignment_audit
    UNION ALL SELECT changed_at FROM role_permission_audit
    UNION ALL SELECT changed_at FROM admin_assignment_audit
)
INSERT INTO seed_checks
SELECT 'Все времена находятся внутри выбранного периода', (SELECT count(*) = 0 FROM (
    SELECT 1 FROM times CROSS JOIN seed_period period
    WHERE happened_at < period.starts_at OR happened_at >= period.ends_at
) invalid_rows);

DO $$
DECLARE
    failures text;
BEGIN
    SELECT string_agg(name, ', ' ORDER BY name) INTO failures
    FROM seed_checks WHERE passed IS DISTINCT FROM true;
    IF failures IS NOT NULL THEN
        RAISE EXCEPTION 'Проверка набора данных не пройдена: %', failures;
    END IF;
END;
$$;
