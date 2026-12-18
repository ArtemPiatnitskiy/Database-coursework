-- Only for the five-year stress profile. Member 15 is employee 18.
BEGIN;
DO $$
DECLARE
    rid bigint;
    grants_before bigint;
BEGIN
    IF (SELECT count(*) FROM role_requests) <> 950000
        OR (SELECT count(*) FROM role_assignment_audit) <> 1739000
        OR (SELECT count(*) FROM v_current_role_assignments) <> 276000
        OR (SELECT count(*) FROM v_pending_role_requests) <> 9500
        OR EXISTS (
            SELECT project_id, count(*) FROM v_pending_role_requests GROUP BY project_id
            EXCEPT
            SELECT project_id, pending_end_of_month FROM mv_monthly_role_request_stats
            WHERE month_start = date '2026-12-01'
        ) THEN
        RAISE EXCEPTION 'Unexpected counts or monthly balance';
    END IF;
    SELECT request_id INTO STRICT rid FROM v_pending_role_requests
    WHERE employee_id = 18 AND project_id = 1 AND role_id = 2;
    SELECT count(*) INTO grants_before FROM role_assignment_audit
    WHERE employee_id = 18 AND role_id = 2;
    IF employee_has_document_access(18, 1, 'edit') THEN
        RAISE EXCEPTION 'Unexpected edit access';
    END IF;
    BEGIN
        CALL approve_role_request(rid, 18, NULL);
        RAISE EXCEPTION 'Unauthorized approval';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
    CALL approve_role_request(rid, 2, NULL);
    IF NOT employee_has_document_access(18, 1, 'edit')
        OR NOT EXISTS (SELECT FROM v_current_role_assignments v JOIN role_assignments a USING (assignment_id)
                       WHERE a.source_request_id = rid)
        OR NOT EXISTS (SELECT FROM role_assignment_audit WHERE employee_id = 18
                       AND basis_request_id = rid AND action = 'grant') THEN
        RAISE EXCEPTION 'Missing access, assignment or grant';
    END IF;
    CALL revoke_project_role(15, 2, 2, 'Проверка');
    IF employee_has_document_access(18, 1, 'edit')
        OR (SELECT count(*) FROM role_assignment_audit
            WHERE employee_id = 18 AND role_id = 2) <> grants_before + 2 THEN
        RAISE EXCEPTION 'Unexpected access or audit after revoke';
    END IF;
    rid := submit_role_request(18, 1, 2, 'Проверка');
    CALL reject_role_request(rid, 2, 'Проверка отказа');
    IF NOT EXISTS (SELECT FROM role_requests WHERE request_id = rid AND status = 'rejected') THEN
        RAISE EXCEPTION 'Missing rejection';
    END IF;
END;
$$;
ROLLBACK;
