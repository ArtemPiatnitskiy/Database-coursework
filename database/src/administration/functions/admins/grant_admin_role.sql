CREATE OR REPLACE FUNCTION grant_admin_role(
	p_actor_employee_id bigint,
	p_employee_id bigint,
	p_admin_role_code text,
	p_project_id bigint DEFAULT NULL
)
	RETURNS bigint
	LANGUAGE plpgsql
AS
$$
DECLARE
	v_admin_role_id bigint;
	v_assignment_id bigint;
BEGIN
	SELECT admin_role_id
	INTO v_admin_role_id
	FROM admin_roles
	WHERE code = p_admin_role_code;
	
	IF v_admin_role_id IS NULL THEN
		RAISE EXCEPTION
			'Неизвестная административная роль: %',
			p_admin_role_code
			USING ERRCODE = 'invalid_parameter_value';
	END IF;
	
	IF NOT EXISTS (SELECT 1
	               FROM admin_assignments a
		                    JOIN admin_roles r
		                         USING (admin_role_id)
	               WHERE a.employee_id = p_actor_employee_id
	                 AND a.project_id IS NULL
	                 AND (
		               r.code = 'superadmin'
			               OR (
			               r.code = 'system_admin'
				               AND p_admin_role_code = 'project_admin'
			               )
		               )) THEN
		RAISE EXCEPTION
			'Недостаточно полномочий для выдачи административной роли'
			USING ERRCODE = 'insufficient_privilege';
	END IF;
	
	PERFORM SET_CONFIG(
					   'app.actor_employee_id',
	                   p_actor_employee_id::text,
	                   TRUE
	        );
	
	INSERT INTO admin_assignments (
		employee_id
	,   admin_role_id
	,   project_id
	)
	VALUES (
		p_employee_id
	,   v_admin_role_id
	,   p_project_id
	)
	RETURNING admin_assignment_id INTO v_assignment_id;
	
	RETURN v_assignment_id;
END;
$$;
