-- Runner загружает схему, модули из role_requests.sql и fixture.
-- Ожидаемые ошибки ловятся во вложенных блоках с откатом их изменений.
CREATE FUNCTION test_assert(p_condition boolean, p_label text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    IF p_condition IS DISTINCT FROM true THEN
        RAISE EXCEPTION 'FAIL: %', p_label;
    END IF;
    RAISE NOTICE 'PASS: %', p_label;
END;
$$;

CREATE FUNCTION test_expect_error(
    p_sql text, p_state text, p_message_pattern text, p_label text
)
RETURNS void LANGUAGE plpgsql AS $$
DECLARE
    v_state text;
    v_message text;
BEGIN
    BEGIN
        EXECUTE p_sql;
    EXCEPTION WHEN OTHERS THEN
        GET STACKED DIAGNOSTICS
            v_state = RETURNED_SQLSTATE, v_message = MESSAGE_TEXT;
        IF v_state <> p_state OR v_message !~ p_message_pattern THEN
            RAISE EXCEPTION 'FAIL: %; unexpected [%] %',
                p_label, v_state, v_message;
        END IF;
        RAISE NOTICE 'PASS: % [%]', p_label, v_state;
        RETURN;
    END;
    RAISE EXCEPTION 'FAIL: %; expected error, got success', p_label;
END;
$$;

SELECT test_assert(can_manage_role_assignments(2, 1), 'project admin: own project');
SELECT test_assert(NOT can_manage_role_assignments(2, 2), 'project admin: other project denied');
SELECT test_assert(can_manage_role_assignments(1, 2), 'system admin: other project');
SELECT test_assert(can_manage_role_assignments(7, 1), 'superadmin: global scope');
SELECT test_assert(NOT can_manage_role_assignments(5, 1), 'another employee cannot inherit global privileges');
SELECT test_assert(NOT can_manage_role_assignments(999, 1), 'missing actor has no privileges');
SELECT test_assert(NOT has_role_assignment(2, 1), 'no initial assignments');

CALL check_text(NULL, 'Optional text');
SELECT test_assert(true, 'NULL text allowed by optional text validator');
SELECT test_expect_error($q$CALL check_text('   ', 'Text')$q$, 'P0001', 'пустой', 'blank text rejected');
SELECT test_expect_error($q$CALL check_text(repeat('x', 2001), 'Text')$q$, 'P0001', 'длина', 'text over 2000 characters rejected');
SELECT test_expect_error($q$SELECT submit_role_request(5, 1, 1, 'Reason')$q$, 'P0001', 'не найден', 'submit: missing membership');
SELECT test_expect_error($q$SELECT submit_role_request(3, 1, 3, 'Reason')$q$, 'P0001', 'Роль.*не найдена', 'submit: role from another project');

DO $$
DECLARE
    v_request bigint;
    v_other_request bigint;
    v_bad_request bigint;
    v_count bigint;
    v_events bigint;
    v_time timestamptz;
BEGIN
    v_request := submit_role_request(3, 1, 1, 'Original reason');
    PERFORM test_assert((SELECT status = 'pending' AND reason = 'Original reason'
        AND decided_at IS NULL AND member_id = 2 AND role_id = 1
        FROM role_requests WHERE request_id = v_request), 'submit: persisted pending request and returned ID');

    PERFORM test_expect_error(format('CALL reject_role_request(%s, 2, NULL)', v_request),
        'P0001', 'NULL', 'reject: mandatory comment');
    PERFORM test_expect_error(format('CALL reject_role_request(%s, 4, ''Denied'')', v_request),
        'P0001', 'полномочий', 'reject: admin of another project denied');
    PERFORM test_expect_error(format('CALL reject_role_request(%s, 999, ''Denied'')', v_request),
        'P0001', 'не найден', 'reject: missing actor');
    PERFORM test_expect_error('CALL reject_role_request(999, 2, ''Denied'')',
        'P0002', '.', 'reject: missing request preserves NO_DATA_FOUND');

    CALL reject_role_request(v_request, 2, 'Not needed');
    PERFORM test_assert((SELECT status = 'rejected' AND comment = 'Not needed'
        AND reason = 'Original reason' AND decided_by_employee_id = 2
        AND decided_by_name = 'Project A admin' AND decided_at >= submitted_at
        FROM role_requests WHERE request_id = v_request), 'reject: complete decision, original reason preserved');
    PERFORM test_assert(NOT EXISTS(SELECT 1 FROM role_assignments)
        AND NOT EXISTS(SELECT 1 FROM role_assignment_audit), 'reject: no assignment and no grant/revoke event');
    PERFORM test_expect_error(format('CALL approve_role_request(%s, 2, NULL)', v_request),
        'P0001', 'уже обработана', 'processed request cannot be approved');

    v_request := submit_role_request(3, 1, 1, 'Need access');
    CALL approve_role_request(v_request, 2, NULL);
    PERFORM test_assert((SELECT rr.status = 'approved' AND rr.comment IS NULL
        AND rr.decided_at = ra.assigned_at AND a.changed_at = ra.assigned_at
        AND ra.source_request_id = rr.request_id AND a.basis_request_id = rr.request_id
        AND a.actor_employee_id = 2 AND a.employee_id = 3 AND a.action = 'grant'
        AND a.basis = 'Одобрение заявки №' || rr.request_id
        FROM role_requests rr JOIN role_assignments ra ON ra.source_request_id = rr.request_id
        JOIN role_assignment_audit a ON a.basis_request_id = rr.request_id
        WHERE rr.request_id = v_request), 'approve: decision, assignment, audit, fallback basis and identical timestamps');
    PERFORM test_assert(has_role_assignment(2, 1), 'has_role_assignment after approval');
    PERFORM test_expect_error(format('CALL reject_role_request(%s, 2, ''Denied'')', v_request),
        'P0001', 'уже обработана', 'approved request cannot be rejected');
    PERFORM test_expect_error('SELECT submit_role_request(3, 1, 1, ''Again'')',
        'P0001', 'уже выдана', 'submit: active role rejected');

    -- Состояние «заявка pending, роль уже выдана» допустимо в исходных данных.
    INSERT INTO role_requests(member_id, role_id, reason) VALUES (2, 1, 'Pending duplicate')
        RETURNING request_id INTO v_other_request;
    SELECT count(*) INTO v_events FROM role_assignment_audit;
    PERFORM test_expect_error(format('CALL approve_role_request(%s, 2, NULL)', v_other_request),
        'P0001', 'уже выдана', 'approve: existing assignment denied');
    PERFORM test_assert((SELECT status = 'pending' AND decided_at IS NULL
        FROM role_requests WHERE request_id = v_other_request)
        AND (SELECT count(*) FROM role_assignment_audit) = v_events,
        'failed approval preserves pending request and audit');

    INSERT INTO role_requests(member_id, role_id, reason) VALUES (2, 3, 'Invalid project pair')
        RETURNING request_id INTO v_bad_request;
    PERFORM test_expect_error(format('CALL approve_role_request(%s, 2, NULL)', v_bad_request),
        'P0001', 'не совпадают', 'approve: projects must match');
    PERFORM test_expect_error(format('CALL reject_role_request(%s, 2, ''Denied'')', v_bad_request),
        'P0001', 'не совпадают', 'reject: projects must match');

    -- Внешний контекст намеренно отличается от автора / основания внутренней операции.
    PERFORM set_config('app.actor_employee_id', '1', true);
    PERFORM set_config('app.role_assignment_basis', 'Outer operation', true);
    CALL grant_project_role(2, 2, 2, '  Direct grant  ');
    PERFORM test_assert(current_setting('app.actor_employee_id') = '1'
        AND current_setting('app.role_assignment_basis') = 'Outer operation',
        'grant restores pre-existing outer context');
    PERFORM test_assert((SELECT source_request_id IS NULL FROM role_assignments
        WHERE member_id = 2 AND role_id = 2)
        AND EXISTS(SELECT 1 FROM role_assignment_audit WHERE action = 'grant'
            AND role_id = 2 AND employee_id = 3 AND actor_employee_id = 2
            AND basis = 'Direct grant' AND basis_request_id IS NULL),
        'direct grant records inner actor and trimmed basis');
    PERFORM test_expect_error('CALL grant_project_role(2, 2, 2, ''Again'')',
        'P0001', 'уже выдана', 'grant: duplicate assignment denied');
    PERFORM test_expect_error('CALL grant_project_role(2, 4, 4, ''Denied'')',
        'P0001', 'полномочий', 'grant: actor from another project denied');
    PERFORM test_expect_error('CALL grant_project_role(2, 3, 2, ''Wrong role'')',
        'P0001', 'Роль.*не найдена', 'grant: role from another project denied');
    PERFORM test_expect_error('CALL grant_project_role(999, 2, 2, ''Missing member'')',
        'P0001', 'не принадлежит', 'grant: missing membership denied');
    PERFORM test_expect_error('CALL grant_project_role(2, 4, 2, NULL)',
        'P0001', 'NULL', 'grant: NULL basis denied');
    PERFORM test_expect_error('CALL grant_project_role(2, 4, 2, ''   '')',
        'P0001', 'пустой', 'grant: blank basis denied');

    PERFORM test_expect_error('CALL revoke_project_role(2, 2, 4, ''Denied'')',
        'P0001', 'полномочий', 'revoke: actor from another project denied');
    v_time := clock_timestamp();
    CALL revoke_project_role(2, 2, 1, '  Direct revoke  ');
    PERFORM test_assert(NOT has_role_assignment(2, 2)
        AND EXISTS(SELECT 1 FROM role_assignment_audit WHERE action = 'revoke'
            AND role_id = 2 AND employee_id = 3 AND actor_employee_id = 1
            AND basis = 'Direct revoke' AND basis_request_id IS NULL AND changed_at >= v_time),
        'direct revoke removes assignment and records current revoke event');
    PERFORM test_assert(current_setting('app.actor_employee_id') = '1'
        AND current_setting('app.role_assignment_basis') = 'Outer operation',
        'revoke restores pre-existing outer context');
    PERFORM test_expect_error('CALL revoke_project_role(2, 2, 1, ''Again'')',
        'P0001', 'не назначена', 'revoke: repeated revoke denied');
    PERFORM test_expect_error('CALL revoke_project_role(2, 1, 1, NULL)',
        'P0001', 'NULL', 'revoke: NULL basis denied');
    PERFORM test_expect_error('CALL revoke_project_role(2, 1, 1, ''   '')',
        'P0001', 'пустой', 'revoke: blank basis denied');

    CALL revoke_project_role(2, 1, 1, 'Revoke approved role');
    PERFORM test_assert(NOT has_role_assignment(2, 1)
        AND (SELECT status = 'approved' FROM role_requests WHERE request_id = v_request)
        AND EXISTS(SELECT 1 FROM role_assignment_audit WHERE action = 'grant'
            AND basis_request_id = v_request)
        AND EXISTS(SELECT 1 FROM role_assignment_audit WHERE action = 'revoke'
            AND role_id = 1 AND basis_request_id IS NULL AND basis = 'Revoke approved role'),
        'revoke of approval: decision and grant history preserved, revoke request ID is NULL');

    -- Отсутствие контекста должно блокировать прямую запись через триггер.
    PERFORM set_config('app.actor_employee_id', '', true);
    PERFORM set_config('app.role_assignment_basis', '', true);
    PERFORM test_expect_error('INSERT INTO role_assignments(member_id, role_id) VALUES (2, 4)',
        'P0001', 'v_actor_text', 'direct INSERT without actor context denied');
    CALL grant_project_role(2, 2, 2, 'Setup for failed revoke');
    PERFORM test_assert(current_setting('app.actor_employee_id') = ''
        AND current_setting('app.role_assignment_basis') = '', 'grant restores empty context');
    PERFORM test_expect_error('DELETE FROM role_assignments WHERE member_id = 2 AND role_id = 2',
        'P0001', 'v_actor_text', 'direct DELETE without actor context denied');
    PERFORM test_assert(has_role_assignment(2, 2), 'failed direct DELETE preserves assignment');

    -- Ошибка во внутренней операции отменяет только вложенный блок,
    -- успешные предшествующие операции текущей транзакции остаются.
    v_other_request := submit_role_request(6, 1, 4, 'Rollback nested operation');
    SELECT count(*) INTO v_count FROM role_requests;
    BEGIN
        CALL reject_role_request(v_other_request, 2, 'Temporary decision');
        RAISE EXCEPTION 'Deliberate nested rollback';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Deliberate nested rollback' THEN RAISE; END IF;
    END;
    PERFORM test_assert((SELECT status = 'pending' AND decided_at IS NULL
        FROM role_requests WHERE request_id = v_other_request)
        AND (SELECT count(*) FROM role_requests) = v_count,
        'nested rollback cancels successful decision and keeps earlier request');
END;
$$;

-- Искусственный отказ журнала проверяет атомарность составных операций.
-- Создаётся только в тестовой схеме, производственные функции не меняются.
CREATE FUNCTION test_fail_audit() RETURNS trigger LANGUAGE plpgsql AS $$
BEGIN
    RAISE EXCEPTION 'Deliberate audit failure';
END;
$$;
CREATE TRIGGER test_audit_failure BEFORE INSERT ON role_assignment_audit
FOR EACH ROW EXECUTE FUNCTION test_fail_audit();

DO $$
DECLARE
    v_request bigint;
    v_events bigint;
BEGIN
    PERFORM set_config('app.actor_employee_id', '1', true);
    PERFORM set_config('app.role_assignment_basis', 'Outer failure test', true);
    SELECT count(*) INTO v_events FROM role_assignment_audit;
    PERFORM test_expect_error('CALL grant_project_role(2, 4, 2, ''Must fail'')',
        'P0001', 'Deliberate audit failure', 'grant propagates audit failure');
    PERFORM test_assert(NOT has_role_assignment(2, 4)
        AND current_setting('app.actor_employee_id') = '1'
        AND current_setting('app.role_assignment_basis') = 'Outer failure test',
        'failed grant rolls back assignment and temporary context');

    v_request := submit_role_request(6, 1, 1, 'Atomic approval');
    PERFORM test_expect_error(format('CALL approve_role_request(%s, 2, NULL)', v_request),
        'P0001', 'Deliberate audit failure', 'approve propagates audit failure');
    PERFORM test_assert((SELECT status = 'pending' AND decided_at IS NULL
        AND decided_by_employee_id IS NULL AND decided_by_name IS NULL
        FROM role_requests WHERE request_id = v_request)
        AND NOT has_role_assignment(4, 1), 'failed approval rolls back both decision and assignment');

    PERFORM test_expect_error('CALL revoke_project_role(2, 2, 2, ''Must fail'')',
        'P0001', 'Deliberate audit failure', 'revoke propagates audit failure');
    PERFORM test_assert(has_role_assignment(2, 2)
        AND current_setting('app.actor_employee_id') = '1'
        AND current_setting('app.role_assignment_basis') = 'Outer failure test'
        AND (SELECT count(*) FROM role_assignment_audit) = v_events,
        'failed revoke restores assignment, context and unchanged audit');
END;
$$;

DROP TRIGGER test_audit_failure ON role_assignment_audit;
SELECT 'Sequential checks completed; runner will roll back the entire test schema.';
