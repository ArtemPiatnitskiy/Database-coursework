-- ПРОЦЕДУРА change_role_permission
-- Атомарно выдаёт (grant) или отзывает (revoke) право проектной роли:
-- grant - создаёт permission и привязывает его к роли
-- revoke - удаляет связь роли с разрешением.
-- Перед изменением выставляет контекст аудита app.actor_employee_id и
-- app.audit_basis, поэтому триггер role_permissions_audit_trg сам пишет
-- событие в role_permission_audit.
-- Проверку, что роль и документ из одного проекта выполняет
-- role_permissions_validate_trg.

CREATE OR REPLACE PROCEDURE change_role_permission(
    p_actor_employee_id bigint,
    p_role_id bigint,
    p_document_id bigint,
    p_operation_name text,
    p_action text, -- grant или revoke
    p_basis text
)
LANGUAGE plpgsql
AS $$
DECLARE
    v_op_id bigint;
    v_perm_id bigint;
BEGIN
    IF p_action IS NULL OR p_action NOT IN ('grant', 'revoke') THEN
        RAISE EXCEPTION 'Недопустимое действие "%". Ожидается grant или revoke', p_action
            USING ERRCODE = '22023';
    END IF;

    IF p_basis IS NULL OR btrim(p_basis) = '' THEN
        RAISE EXCEPTION 'Необходимо указать основание изменения прав (basis)'
            USING ERRCODE = '23514';
    END IF;

    IF NOT EXISTS (SELECT 1 FROM employees WHERE employee_id = p_actor_employee_id) THEN
        RAISE EXCEPTION 'Сотрудник-инициатор (ID=%) не найден', p_actor_employee_id
            USING ERRCODE = '23503';
    END IF;

    SELECT operation_id INTO v_op_id
    FROM operations
    WHERE name = btrim(p_operation_name);

    IF v_op_id IS NULL THEN
        RAISE EXCEPTION 'Операция "%" не найдена в справочнике', p_operation_name
            USING ERRCODE = '23503';
    END IF;

    -- Контекст аудита действует только до конца текущей транзакции
    PERFORM set_config('app.actor_employee_id', p_actor_employee_id::text, true);
    PERFORM set_config('app.audit_basis', btrim(p_basis), true);

    IF p_action = 'grant' THEN
        -- Создаём разрешение (документ + операция), если его ещё нет
		-- DO UPDATE заставляет базу всегда вернуть permission_id в переменную v_perm_id 
		-- независимо от того, создали мы разрешение только что или оно уже было в таблице.
        INSERT INTO permissions (document_id, operation_id)
        VALUES (p_document_id, v_op_id)
        ON CONFLICT (document_id, operation_id)
        DO UPDATE SET document_id = EXCLUDED.document_id
        RETURNING permission_id INTO v_perm_id;

        -- Привязываем разрешение к роли (сработают триггеры валидации и аудита)
        INSERT INTO role_permissions (role_id, permission_id)
        VALUES (p_role_id, v_perm_id)
        ON CONFLICT DO NOTHING;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Право "%" на документ % уже назначено роли %',
                p_operation_name, p_document_id, p_role_id
                USING ERRCODE = '23505';
        END IF;
    ELSE -- p_action = 'revoke'
        SELECT permission_id INTO v_perm_id
        FROM permissions
        WHERE document_id = p_document_id
          AND operation_id = v_op_id;

        IF v_perm_id IS NULL THEN
            RAISE EXCEPTION 'Разрешение "%" для документа % не зарегистрировано',
                p_operation_name, p_document_id
                USING ERRCODE = 'P0002';
        END IF;

        DELETE FROM role_permissions
        WHERE role_id = p_role_id
          AND permission_id = v_perm_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'У роли % отсутствует право "%" на документ %',
                p_role_id, p_operation_name, p_document_id
                USING ERRCODE = 'P0002';
        END IF;
    END IF;
END;
$$;
