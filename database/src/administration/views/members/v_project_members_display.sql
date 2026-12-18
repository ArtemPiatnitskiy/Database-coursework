CREATE OR REPLACE VIEW v_project_members_display AS
SELECT m.member_id, m.project_id, m.employee_id, e.full_name
FROM project_members m
JOIN employees e USING (employee_id);
