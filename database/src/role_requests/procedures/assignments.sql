CREATE OR REPLACE PROCEDURE grant_project_role(
    p_member_id bigint,
    p_role_id bigint,
    p_actor_employee_id bigint,
    p_basis text
)
LANGUAGE plpgsql
AS $$
    DECLARE
        v_project_id bigint;
        v_basis text;

        v_previous_actor text;
        v_previous_basis text;
    BEGIN
        IF p_basis IS NULL THEN
            RAISE EXCEPTION
                'Основание выдачи роли не может быть NULL';
        end if;

        CALL check_text(p_basis, 'Основание выдачи роли');

        v_basis := BTRIM(p_basis);

        SELECT
            pm.project_id
        INTO v_project_id
        FROM project_members AS pm
        WHERE pm.member_id = p_member_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Сотрудник % не принадлежит проекту %', p_member_id, v_project_id;
        end if;

        IF NOT can_manage_role_assignments(
            p_actor_employee_id,
            v_project_id
            ) THEN
            RAISE EXCEPTION
                'Сотрудник % не имеет полномочий для управления проектом %',
                p_actor_employee_id, v_project_id;
        end if;

        IF NOT EXISTS(
            SELECT
            pr.role_id
        FROM project_roles AS pr
        WHERE project_id = v_project_id AND role_id = p_role_id
        ) THEN
            RAISE EXCEPTION
                'Роль % не найдена в проекте %', p_role_id, v_project_id;
        end if;

        IF has_role_assignment(p_member_id, p_role_id) THEN
            RAISE EXCEPTION 'Роль уже выдана участнику';
        END IF;

        v_previous_actor :=
            current_setting(
                    'app.actor_employee_id',
                    true
            );
        v_previous_basis :=
            current_setting(
                    'app.role_assignment_basis',
                    true
            );


        PERFORM set_config(
                'app.actor_employee_id',
                p_actor_employee_id::text,
                true
            );

        PERFORM set_config(
                'app.role_assignment_basis',
                v_basis,
                true
            );

        INSERT INTO role_assignments (member_id, role_id, assigned_at)
        VALUES (
                p_member_id,
                p_role_id,
                clock_timestamp()
        );

        PERFORM set_config(
                'app.actor_employee_id',
                COALESCE(v_previous_actor, ''),
                true
            );

        PERFORM set_config(
                'app.role_assignment_basis',
                COALESCE(v_previous_basis, ''),
                true
            );

    end;
$$;


CREATE OR REPLACE PROCEDURE revoke_project_role(
    p_member_id bigint,
    p_role_id bigint,
    p_actor_employee_id bigint,
    p_basis text
)
LANGUAGE plpgsql
AS $$
    DECLARE
        v_project_id bigint;
        v_basis text;

        v_previous_actor text;
        v_previous_basis text;

        v_assignment_id bigint;
    BEGIN
        IF p_basis IS NULL THEN
            RAISE EXCEPTION
                'Основание отзыва роли не может быть NULL';
        end if;

        CALL check_text(p_basis, 'Основание отзыва роли');

        v_basis := BTRIM(p_basis);

        SELECT
            pm.project_id
        INTO v_project_id
        FROM project_members AS pm
        WHERE pm.member_id = p_member_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Участник % не принадлежит проекту', p_member_id;
        end if;

        IF NOT can_manage_role_assignments(
            p_actor_employee_id,
            v_project_id
            ) THEN
            RAISE EXCEPTION
                'Сотрудник % не имеет полномочий для управления проектом %',
                p_actor_employee_id, v_project_id;
        end if;

        v_previous_actor :=
            current_setting(
                    'app.actor_employee_id',
                    true
            );
        v_previous_basis :=
            current_setting(
                    'app.role_assignment_basis',
                    true
            );


        PERFORM set_config(
                'app.actor_employee_id',
                p_actor_employee_id::text,
                true
            );

        PERFORM set_config(
                'app.role_assignment_basis',
                v_basis,
                true
            );
        DELETE FROM role_assignments
            WHERE member_id = p_member_id AND role_id = p_role_id
        RETURNING assignment_id INTO v_assignment_id;

        IF NOT FOUND THEN
        RAISE EXCEPTION
            'Роль % не назначена участнику %',
            p_role_id, p_member_id;
        end if;

        PERFORM set_config(
                'app.actor_employee_id',
                COALESCE(v_previous_actor, ''),
                true
            );

        PERFORM set_config(
                'app.role_assignment_basis',
                COALESCE(v_previous_basis, ''),
                true
            );
    end;
$$;


