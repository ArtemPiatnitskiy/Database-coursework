SELECT set_config('app.actor_employee_id', '1', true);

INSERT INTO admin_assignments (admin_assignment_id, employee_id, admin_role_id, project_id, assigned_at)
OVERRIDING SYSTEM VALUE
SELECT s.assignment_id, s.employee_id, r.admin_role_id, s.project_id, s.issued_at
FROM seed_admin_lifecycle s JOIN admin_roles r USING (code)
ORDER BY s.assignment_id;

-- Триггер запишет grant при INSERT и revoke при DELETE.
DELETE FROM admin_assignments a USING seed_admin_lifecycle s
WHERE a.admin_assignment_id = s.assignment_id AND s.revoked_at IS NOT NULL;
