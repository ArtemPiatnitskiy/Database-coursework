-- Соотношение помогает выбрать проекты для проверки достаточности администрирования.
-- Проектные администраторы включены в число участников; без администраторов соотношение NULL.
CREATE OR REPLACE FUNCTION get_project_administration_report(p_actor_employee_id bigint)
RETURNS TABLE (
    project_id bigint,
    project_name varchar(256),
    member_count bigint,
    project_admin_count bigint,
    members_per_project_admin numeric
)
LANGUAGE plpgsql
STABLE
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM admin_assignments a
        JOIN admin_roles r ON r.admin_role_id = a.admin_role_id
        WHERE a.employee_id = p_actor_employee_id
          AND a.project_id IS NULL
          AND r.code IN ('system_admin', 'superadmin')
    ) THEN
        RAISE EXCEPTION 'Недостаточно полномочий для просмотра отчёта по администрированию проектов'
            USING ERRCODE = 'insufficient_privilege';
    END IF;

    RETURN QUERY
    WITH member_counts AS (
        SELECT m.project_id, count(*) AS member_count
        FROM project_members m
        GROUP BY m.project_id
    ), admin_counts AS (
        SELECT a.project_id, count(*) AS project_admin_count
        FROM admin_assignments a
        JOIN admin_roles r ON r.admin_role_id = a.admin_role_id
        WHERE r.code = 'project_admin'
        GROUP BY a.project_id
    )
    SELECT p.project_id, p.name,
           coalesce(m.member_count, 0), coalesce(a.project_admin_count, 0),
           round(coalesce(m.member_count, 0)::numeric
                 / nullif(coalesce(a.project_admin_count, 0), 0), 2)
    FROM projects p
    LEFT JOIN member_counts m ON m.project_id = p.project_id
    LEFT JOIN admin_counts a ON a.project_id = p.project_id
    ORDER BY p.project_id;
END;
$$;
