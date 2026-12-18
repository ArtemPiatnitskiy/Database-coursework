-- Только для пустой изолированной схемы, созданной тестовым runner.
INSERT INTO employees (full_name) VALUES
    ('Global admin'), ('Project A admin'), ('Applicant'),
    ('Project B admin'), ('Employee without privileges'),
    ('Second applicant'), ('Global superadmin');

INSERT INTO projects (name) VALUES ('Test project A'), ('Test project B');

INSERT INTO project_members (employee_id, project_id) VALUES
    (2, 1), (3, 1), (4, 2), (6, 1), (3, 2);

INSERT INTO admin_assignments (employee_id, admin_role_id, project_id)
SELECT e.employee_id, ar.admin_role_id, e.project_id
FROM (VALUES
    (1, 'system_admin', NULL::bigint),
    (2, 'project_admin', 1::bigint),
    (4, 'project_admin', 2::bigint),
    (7, 'superadmin', NULL::bigint)
) AS e(employee_id, code, project_id)
JOIN admin_roles AS ar ON ar.code = e.code;

INSERT INTO project_roles (project_id, name) VALUES
    (1, 'Reader'), (1, 'Editor'), (2, 'Other project reader'),
    (1, 'Reviewer');
