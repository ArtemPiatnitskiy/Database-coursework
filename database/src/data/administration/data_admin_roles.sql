INSERT INTO admin_roles (admin_role_id, code)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 'project_admin'),
    (2, 'system_admin'),
    (3, 'superadmin')
ON CONFLICT (code) DO NOTHING;

SELECT setval(pg_get_serial_sequence('admin_roles', 'admin_role_id'),
              (SELECT max(admin_role_id) FROM admin_roles));
