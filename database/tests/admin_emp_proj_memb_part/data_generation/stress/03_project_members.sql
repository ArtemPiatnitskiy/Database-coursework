INSERT INTO project_members (employee_id, project_id)
SELECT 3 + ((p.project_id * 37 + n - 1 + 20261118) % 9998), p.project_id
FROM projects p
CROSS JOIN LATERAL generate_series(
    1, CASE WHEN p.project_id <= 10 THEN 5000
            WHEN p.project_id <= 190 THEN 800 ELSE 0 END
) AS n
ORDER BY p.project_id, n;
