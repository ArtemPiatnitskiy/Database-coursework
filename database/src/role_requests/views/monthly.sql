CREATE MATERIALIZED VIEW mv_monthly_role_request_stats AS
WITH request_events AS (
    SELECT
        rr.request_id,
        pm.project_id,
        rr.submitted_at AS event_at,
        'submitted' AS event_type,
        NULL::interval AS review_interval
    FROM role_requests AS rr
    JOIN project_members AS pm
    USING (member_id)

    UNION ALL

    SELECT
        rr.request_id,
        pm.project_id,
        rr.decided_at AS event_at,
        rr.status AS event_type,
        rr.decided_at - rr.submitted_at AS review_interval
    FROM role_requests AS rr
    JOIN project_members AS pm
    USING (member_id)
    WHERE rr.status IN ('approved', 'rejected')

    UNION ALL

    SELECT rr.request_id, pm.project_id, rr.cancelled_at, 'cancelled', NULL::interval
    FROM role_requests AS rr
    JOIN project_members AS pm USING (member_id)
    WHERE rr.status = 'cancelled'
),
monthly_stats AS (
    SELECT
        project_id,
        COUNT(*) FILTER (WHERE event_type = 'submitted') AS submitted_count,
        date_trunc(
            'month',
            event_at AT TIME ZONE 'Europe/Moscow'
        )::date AS month_start,
        COUNT(*) FILTER (WHERE event_type = 'approved') AS approved_count,
        COUNT(*) FILTER (WHERE event_type = 'rejected') AS rejected_count,
        COUNT(*) FILTER (WHERE event_type = 'cancelled') AS cancelled_count,
        AVG(review_interval) AS average_review_interval
    FROM request_events AS re
    GROUP BY project_id, month_start
),
calendar AS (
    SELECT
        g.month_start::date AS month_start
    FROM generate_series(
        (SELECT MIN(month_start)::timestamp FROM monthly_stats),
        date_trunc(
            'month',
            CURRENT_TIMESTAMP AT TIME ZONE 'Europe/Moscow'
        ),
        interval '1 month'
    ) AS g(month_start)
),
project_months AS (
    SELECT
        ms.project_id,
        c.month_start
    FROM calendar AS c
    CROSS JOIN (SELECT DISTINCT project_id FROM monthly_stats) AS ms
),
complete_monthly_stats AS (
    SELECT
        pm.project_id,
        pm.month_start,
        COALESCE(ms.submitted_count, 0) AS submitted_count,
        COALESCE(ms.approved_count, 0) AS approved_count,
        COALESCE(ms.rejected_count, 0) AS rejected_count,
        COALESCE(ms.cancelled_count, 0) AS cancelled_count,
        ms.average_review_interval
    FROM project_months AS pm
    LEFT JOIN monthly_stats AS ms
    USING(project_id, month_start)
)
SELECT
    ms.project_id,
    ms.month_start,
    ms.submitted_count,
    ms.approved_count,
    ms.rejected_count,
    ms.cancelled_count,
    SUM(submitted_count - approved_count - rejected_count - cancelled_count)
    OVER (
        PARTITION BY project_id
        ORDER BY month_start
    ) AS pending_end_of_month,
    ms.average_review_interval
FROM complete_monthly_stats AS ms
ORDER BY ms.project_id, ms.month_start;
