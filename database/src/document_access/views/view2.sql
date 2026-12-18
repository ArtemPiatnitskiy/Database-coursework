-- VIEW 2. Каталог готовых к выдаче разрешений по проектам.
-- Бизнес-вопрос: какие разрешения (документ + операция) уже заведены
-- в проекте и доступны для добавления в проектную роль?
CREATE OR REPLACE VIEW v_project_permissions AS
SELECT
    perm.permission_id,
    d.project_id,
    p.name AS project_name,
    d.document_id,
    d.name AS document_name,
    o.operation_id,
    o.name AS operation_name
FROM permissions perm
JOIN documents d ON d.document_id = perm.document_id
JOIN projects p ON p.project_id = d.project_id
JOIN operations o ON o.operation_id = perm.operation_id;

-- Настраиваем роль с role_id = 42 в проекте с project_id = 10
SELECT *
FROM v_project_permissions v
WHERE v.project_id = 10
  AND NOT EXISTS (
      SELECT 1
      FROM role_permissions rp
      WHERE rp.role_id = 42
        AND rp.permission_id = v.permission_id
  )
ORDER BY v.document_id, v.operation_id;