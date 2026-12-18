INSERT INTO admin_roles (admin_role_id, code, scope)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 'project_admin', 'project'),
    (2, 'system_admin', 'system'),
    (3, 'superadmin', 'system')
ON CONFLICT (code) DO NOTHING;

SELECT setval(pg_get_serial_sequence('admin_roles', 'admin_role_id'),
              (SELECT max(admin_role_id) FROM admin_roles));
