-- Показывает наличие межпроектных связей и дублирование ролей
WITH cross_project_links AS (
    SELECT
        pr.project_id,
        pr.role_id,
        pr.name AS role_name,
        perm.permission_id,
        d.project_id AS document_project_id
    FROM role_permissions rp
    JOIN project_roles pr ON pr.role_id = rp.role_id
    JOIN permissions perm ON perm.permission_id = rp.permission_id
    JOIN documents d ON d.document_id = perm.document_id
    WHERE pr.project_id <> d.project_id -- не совпадение id проекта в ролях проекта и доке
),
role_permission_sets AS (
    SELECT
        pr.project_id,
        pr.role_id,
        pr.name AS role_name,
        count(rp.permission_id) AS perm_count,
        array_agg(rp.permission_id ORDER BY rp.permission_id) AS perm_ids
		-- для каждой роли список ее разрешений
    FROM project_roles pr
    JOIN role_permissions rp ON rp.role_id = pr.role_id
    GROUP BY pr.project_id, pr.role_id, pr.name
)
SELECT
    'cross_project_link' AS issue_type,
    project_id,
    role_id,
    role_name,
    format('permission_id=%s относится к проекту %s', permission_id, document_project_id) AS details
FROM cross_project_links

UNION ALL -- оставляем дубликаты, если есть

SELECT
    'duplicate_role_permissions' AS issue_type,
    first_role.project_id,
    first_role.role_id,
    first_role.role_name,
    format('совпадает набор прав с ролью #%s (%s)', second_role.role_id, second_role.role_name) AS details
FROM role_permission_sets first_role
JOIN role_permission_sets second_role
    ON first_role.project_id = second_role.project_id
   AND first_role.role_id < second_role.role_id
   AND first_role.perm_count = second_role.perm_count
   AND first_role.perm_ids = second_role.perm_ids
ORDER BY issue_type, project_id, role_id;
