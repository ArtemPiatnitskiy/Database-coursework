CREATE OR REPLACE VIEW v_admin_assignments_display AS
SELECT a.admin_assignment_id, a.employee_id, r.code AS admin_role, a.project_id, a.assigned_at,
       e.full_name, p.name AS project_name
FROM admin_assignments a
JOIN admin_roles r USING (admin_role_id)
JOIN employees e USING (employee_id)
LEFT JOIN projects p USING (project_id);
