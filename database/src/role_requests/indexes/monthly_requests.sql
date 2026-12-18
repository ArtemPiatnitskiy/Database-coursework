CREATE UNIQUE INDEX monthly_role_requests_by_project
    ON mv_monthly_role_request_stats (project_id, month_start);
