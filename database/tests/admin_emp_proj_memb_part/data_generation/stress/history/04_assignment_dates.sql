-- Дата текущего назначения согласуется с последним событием grant.
UPDATE admin_assignments a
SET assigned_at = h.changed_at
FROM (
    SELECT employee_id, project_id, max(changed_at) AS changed_at
    FROM admin_assignment_audit
    WHERE action = 'grant'
    GROUP BY employee_id, project_id
) h
WHERE a.employee_id = h.employee_id
  AND a.project_id IS NOT DISTINCT FROM h.project_id;
