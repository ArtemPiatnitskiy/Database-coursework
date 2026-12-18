-- Вызывать в SERIALIZABLE; при SQLSTATE 40001 повторять всю транзакцию.
CREATE OR REPLACE PROCEDURE delete_project(
    p_actor_employee_id bigint,
    p_project_id bigint
)
LANGUAGE plpgsql
-- SET ограничивает действие set_config(..., true) временем вызова процедуры.
SET app.actor_employee_id = ''
SET app.role_assignment_basis = ''
SET app.audit_basis = ''
SET app.audit_maintenance = 'off'
AS $$
DECLARE
    v_basis text := format('Удаление проекта №%s', p_project_id);
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) THEN
        RAISE EXCEPTION 'Недостаточно полномочий для удаления проекта'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    PERFORM
    FROM projects
    WHERE project_id = p_project_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Проект не найден'
            USING ERRCODE = 'no_data_found';
    END IF;

    PERFORM set_config('app.actor_employee_id', p_actor_employee_id::text, true);
    PERFORM set_config('app.role_assignment_basis', v_basis, true);
    PERFORM set_config('app.audit_basis', v_basis, true);

    DELETE FROM projects
    WHERE project_id = p_project_id;
END;
$$;
