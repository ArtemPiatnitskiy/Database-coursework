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

-- Суперадминистратору тоже нужна зарегистрированная пара «документ + операция».
CREATE OR REPLACE FUNCTION employee_has_document_access(
    p_employee_id bigint,
    p_document_id bigint,
    p_operation_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
AS $$
    SELECT EXISTS (
        SELECT 1
        FROM v_project_permissions v
        WHERE v.document_id = p_document_id
          AND v.operation_name = btrim(p_operation_name)
          AND v.operation_name IN ('read', 'edit')
          AND (
              EXISTS (
                  SELECT 1 FROM v_admin_assignments_display
                  WHERE employee_id = p_employee_id
                    AND project_id IS NULL AND admin_role = 'superadmin'
              )
              OR EXISTS (
                  SELECT 1
                  FROM project_members m
                  JOIN role_assignments a USING (member_id)
                  WHERE m.employee_id = p_employee_id
                    AND m.project_id = v.project_id
                    AND role_has_document_access(a.role_id, v.document_id, v.operation_name)
              )
          )
    );
$$;
