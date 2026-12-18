WITH reviewed_requests AS (
    SELECT
        rr.request_id,
        pm.project_id,
        rr.decided_by_name,
        rr.decided_at - rr.submitted_at AS review_interval,
        (SELECT SUM(rr2.decided_at - rr2.submitted_at) / COUNT(rr2.request_id)
         FROM role_requests AS rr2
         JOIN project_members AS pm2
         USING (member_id)
         WHERE pm2.project_id = pm.project_id
              AND rr2.status IN ('approved', 'rejected')
              AND rr2.decided_at >= :'date_from'::timestamptz
              AND rr2.decided_at < :'date_to'::timestamptz
             ) AS avg_project_interval
    FROM role_requests AS rr
    JOIN project_members AS pm
    USING (member_id)
    WHERE status IN ('approved', 'rejected') AND
        decided_at >= :'date_from'::timestamptz AND decided_at < :'date_to'::timestamptz
)
SELECT
    r.request_id,
    r.project_id,
    r.decided_by_name,
    r.review_interval,
    r.avg_project_interval
FROM reviewed_requests AS r
WHERE r.review_interval > r.avg_project_interval
ORDER BY r.review_interval DESC, r.project_id, r.request_id;
