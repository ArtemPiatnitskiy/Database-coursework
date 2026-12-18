CREATE OR REPLACE VIEW v_current_role_assignments AS
SELECT
    ra.assignment_id,
    pm.employee_id,
    ra.role_id,
    e.full_name,
    pm.project_id,
    p.name AS project_name,
    pr.name AS role_name,
    ra.assigned_at,
    COALESCE(CAST(ra.source_request_id AS text), 'Прямое действие') AS source_description,
    ra.member_id,
    ra.source_request_id
FROM role_assignments AS ra
JOIN project_roles AS pr
    USING (role_id)
JOIN project_members AS pm
    USING (member_id, project_id)
JOIN projects AS p
    ON pm.project_id = p.project_id
JOIN employees AS e
USING (employee_id);
