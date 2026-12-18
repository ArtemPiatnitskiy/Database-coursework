-- ФИО и название проекта читаются из текущих справочников; после удаления они равны NULL.
-- Порядок audit_id не является гарантированным порядком COMMIT параллельных транзакций.
CREATE OR REPLACE FUNCTION get_admin_assignment_history(
    p_actor_employee_id bigint,
    p_limit integer DEFAULT 50,
    p_offset integer DEFAULT 0,
    p_from timestamptz DEFAULT NULL,
    p_to timestamptz DEFAULT NULL
)
RETURNS TABLE (
    audit_id bigint,
    changed_at timestamptz,
    actor_employee_id bigint,
    actor_full_name varchar(256),
    action varchar(6),
    employee_id bigint,
    full_name varchar(256),
    admin_role_code varchar(20),
    project_id bigint,
    project_name varchar(256)
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r USING (admin_role_id)
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) THEN
        RAISE EXCEPTION 'Недостаточно полномочий для просмотра истории административных назначений'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    IF p_limit IS NULL OR p_limit NOT BETWEEN 1 AND 100
       OR p_offset IS NULL OR p_offset < 0 THEN
        RAISE EXCEPTION 'Размер страницы должен быть от 1 до 100, смещение — неотрицательным'
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    IF p_from IS NOT NULL AND p_to IS NOT NULL AND p_from >= p_to THEN
        RAISE EXCEPTION 'Начало периода должно быть раньше конца'
            USING ERRCODE = 'invalid_parameter_value';
    END IF;

    RETURN QUERY
    SELECT h.audit_id, h.changed_at, h.actor_employee_id, author.full_name,
           h.action, h.employee_id, recipient.full_name, h.admin_role_code,
           h.project_id, p.name
    FROM admin_assignment_audit h
    LEFT JOIN employees author ON author.employee_id = h.actor_employee_id
    LEFT JOIN employees recipient ON recipient.employee_id = h.employee_id
    LEFT JOIN projects p USING (project_id)
    WHERE (p_from IS NULL OR h.changed_at >= p_from)
      AND (p_to IS NULL OR h.changed_at < p_to)
    ORDER BY h.audit_id
    LIMIT p_limit OFFSET p_offset;
END;
$$;
