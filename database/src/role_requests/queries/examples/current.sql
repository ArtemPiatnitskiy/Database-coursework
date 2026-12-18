SELECT *
FROM v_current_role_assignments
WHERE employee_id = :employee_id
ORDER BY assigned_at, assignment_id;
