CREATE UNIQUE INDEX mv_project_monthly_permission_churn_key_idx
    ON mv_project_monthly_permission_churn (project_id, month_start);
