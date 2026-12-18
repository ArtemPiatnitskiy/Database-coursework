-- Вызывать в SERIALIZABLE; при SQLSTATE 40001 повторять всю транзакцию.
CREATE OR REPLACE PROCEDURE delete_employee(
    p_actor_employee_id bigint,
    p_employee_id bigint
)
LANGUAGE plpgsql
-- SET ограничивает действие set_config(..., true) временем вызова процедуры.
SET app.actor_employee_id = ''
SET app.role_assignment_basis = ''
AS $$
DECLARE
    v_basis text := format('Удаление сотрудника №%s', p_employee_id);
    v_actor_role text;
BEGIN
    SELECT r.code INTO v_actor_role
    FROM admin_assignments a
    JOIN admin_roles r USING (admin_role_id)
    WHERE a.employee_id = p_actor_employee_id
      AND a.project_id IS NULL
      AND r.code IN ('system_admin', 'superadmin');

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Недостаточно полномочий для удаления сотрудника'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    PERFORM
    FROM employees
    WHERE employee_id = p_employee_id
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Сотрудник не найден'
            USING ERRCODE = 'no_data_found';
    END IF;

    IF v_actor_role <> 'superadmin' AND EXISTS (
        SELECT 1
        FROM admin_assignments
        WHERE employee_id = p_employee_id
          AND project_id IS NULL
    ) THEN
        RAISE EXCEPTION 'Удаление глобального администратора требует суперадминистратора'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    PERFORM set_config('app.actor_employee_id', p_actor_employee_id::text, true);
    PERFORM set_config('app.role_assignment_basis', v_basis, true);

    DELETE FROM employees
    WHERE employee_id = p_employee_id;
END;
$$;
