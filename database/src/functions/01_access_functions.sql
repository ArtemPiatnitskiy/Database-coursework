-- ФУНКЦИЯ ПРОВЕРКИ ДОСТУПА
-- Может ли проектная роль выполнить операцию над документом.
CREATE OR REPLACE FUNCTION role_has_document_access(
    p_role_id bigint,
    p_document_id bigint,
    p_operation_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM role_permissions rp
        JOIN project_roles pr ON pr.role_id = rp.role_id
        JOIN permissions perm ON perm.permission_id = rp.permission_id
        JOIN documents d ON d.document_id = perm.document_id
        JOIN operations o ON o.operation_id = perm.operation_id
        WHERE rp.role_id = p_role_id
          AND d.document_id = p_document_id
          AND pr.project_id = d.project_id
          AND o.name = btrim(p_operation_name)
    );
$$;