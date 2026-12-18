SELECT *
FROM mv_monthly_role_request_stats
WHERE project_id = :project_id
ORDER BY month_start;
