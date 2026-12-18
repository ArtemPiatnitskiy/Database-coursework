-- Для профиля stress после установки всех трёх модулей. Запускать через psql.
-- Участие 15 принадлежит сотруднику 18, который также состоит в проекте 2001.
\set ON_ERROR_STOP on
BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.actor_employee_id = '99';
SET LOCAL app.role_assignment_basis = 'Внешняя операция';
SET LOCAL app.audit_basis = 'Внешняя операция';
SET LOCAL app.audit_maintenance = 'off';

-- Добавляем назначение по заявке к прямой выдаче, проверяем оба пути каскада.
DO $$
DECLARE
    rid bigint;
BEGIN
    SELECT request_id INTO STRICT rid FROM role_requests
    WHERE member_id = 15 AND role_id = 2 AND status = 'pending';
    CALL approve_role_request(rid, 2, NULL);
    BEGIN
        CALL remove_project_member(18, 1, 15);
        RAISE EXCEPTION 'Исключение без полномочий прошло';
    EXCEPTION WHEN insufficient_privilege THEN NULL;
    END;
END;
$$;

CREATE TEMP TABLE original_grants ON COMMIT DROP AS
SELECT a.assignment_id, a.member_id, a.role_id, m.employee_id, m.project_id
FROM role_assignments a JOIN project_members m USING (member_id);

CREATE TEMP TABLE audit_start ON COMMIT DROP AS
SELECT (SELECT max(audit_id) FROM role_assignment_audit) AS assignments,
       (SELECT max(audit_id) FROM role_permission_audit) AS permissions;

CREATE FUNCTION pg_temp.check_cascade(kind text, reason text)
RETURNS void LANGUAGE plpgsql AS $$
BEGIN
    IF current_setting('app.actor_employee_id') <> '99'
       OR current_setting('app.role_assignment_basis') <> 'Внешняя операция'
       OR current_setting('app.audit_basis') <> 'Внешняя операция' THEN
        RAISE EXCEPTION 'Контекст не восстановлен после %', kind;
    END IF;
    IF EXISTS (
        WITH expected AS (
            SELECT employee_id, role_id, 2::bigint AS actor_employee_id, 'revoke' AS action, reason AS basis
            FROM original_grants
            WHERE CASE kind WHEN 'member' THEN member_id = 15
                            WHEN 'employee' THEN employee_id = 18
                            WHEN 'project' THEN project_id = 1 END
        ), actual AS (
            SELECT employee_id, role_id, actor_employee_id, action, basis
            FROM role_assignment_audit WHERE audit_id > (SELECT assignments FROM audit_start)
        )
        (SELECT * FROM expected EXCEPT ALL SELECT * FROM actual)
        UNION ALL
        (SELECT * FROM actual EXCEPT ALL SELECT * FROM expected)
    ) THEN
        RAISE EXCEPTION 'Пропущенные, лишние или неверные события при %', kind;
    END IF;
    IF EXISTS (
        SELECT FROM original_grants g LEFT JOIN role_assignments a USING (assignment_id)
        WHERE (a.assignment_id IS NULL) IS DISTINCT FROM
              CASE kind WHEN 'member' THEN g.member_id = 15
                        WHEN 'employee' THEN g.employee_id = 18
                        WHEN 'project' THEN g.project_id = 1 END
    ) OR EXISTS (SELECT FROM project_members WHERE member_id = 15)
      OR EXISTS (SELECT FROM role_requests WHERE member_id = 15)
      OR (EXISTS (SELECT FROM employees WHERE employee_id = 18)) = (kind = 'employee')
      OR (EXISTS (SELECT FROM projects WHERE project_id = 1)) = (kind = 'project') THEN
        RAISE EXCEPTION 'Неправильные границы удаления при %', kind;
    END IF;
END;
$$;

SAVEPOINT baseline;
CALL remove_project_member(2, 1, 15);
SELECT pg_temp.check_cascade('member', 'Исключение участника №15 из проекта №1');
ROLLBACK TO baseline;

CALL delete_employee(2, 18);
SELECT pg_temp.check_cascade('employee', 'Удаление сотрудника №18');
ROLLBACK TO baseline;

CALL delete_project(2, 1);
SELECT pg_temp.check_cascade('project', 'Удаление проекта №1');
DO $$
BEGIN
    IF (SELECT count(*) FROM role_permission_audit
        WHERE audit_id > (SELECT permissions FROM audit_start)
          AND action = 'revoke' AND actor_employee_id = 2 AND basis = 'Удаление проекта №1') <> 360 THEN
        RAISE EXCEPTION 'Неверный аудит разрешений';
    END IF;
END;
$$;
ROLLBACK TO baseline;

-- Имитируем отказ записи аудита. Родитель и назначения должны сохраниться.
ALTER TABLE role_assignment_audit ADD CONSTRAINT test_no_revoke CHECK (action <> 'revoke') NOT VALID;
DO $$
DECLARE
    failed_constraint text;
BEGIN
    BEGIN
        CALL remove_project_member(2, 1, 15);
        RAISE EXCEPTION 'Удаление прошло при недоступном аудите';
    EXCEPTION WHEN check_violation THEN
        GET STACKED DIAGNOSTICS failed_constraint = CONSTRAINT_NAME;
        IF failed_constraint <> 'test_no_revoke' THEN RAISE; END IF;
    END;
    IF NOT EXISTS (SELECT FROM project_members WHERE member_id = 15)
       OR (SELECT count(*) FROM role_assignments WHERE member_id = 15) <> 2
       OR EXISTS (SELECT FROM role_assignment_audit WHERE audit_id > (SELECT assignments FROM audit_start)) THEN
        RAISE EXCEPTION 'Откат каскада неполный';
    END IF;
END;
$$;
ROLLBACK;
