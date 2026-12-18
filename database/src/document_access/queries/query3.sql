-- Документы, которые доступны только для чтения.
-- Бизнес-вопрос: какие документы никто не может редактировать, хотя читать
-- их можно? Это кандидаты на выдачу права edit, иначе документ застревает
SELECT DISTINCT
    p.project_id,
    p.name AS project_name,
    d.document_id,
    d.name AS document_name,
    (d.content = '') AS is_draft
FROM documents d
JOIN projects p ON p.project_id = d.project_id
JOIN permissions perm_read
    ON perm_read.document_id = d.document_id
JOIN operations o_read
    ON o_read.operation_id = perm_read.operation_id
   AND o_read.name = 'read' -- берем те, у которых есть операция read
JOIN role_permissions rp_read
    ON rp_read.permission_id = perm_read.permission_id
JOIN project_roles pr_read
    ON pr_read.role_id = rp_read.role_id
   AND pr_read.project_id = d.project_id
WHERE NOT EXISTS (
    SELECT 1
    FROM permissions perm_edit
    JOIN operations o_edit
        ON o_edit.operation_id = perm_edit.operation_id
       AND o_edit.name = 'edit'
    JOIN role_permissions rp_edit
        ON rp_edit.permission_id = perm_edit.permission_id
    JOIN project_roles pr_edit
        ON pr_edit.role_id = rp_edit.role_id
       AND pr_edit.project_id = d.project_id
    WHERE perm_edit.document_id = d.document_id
)
GROUP BY p.project_id, d.document_id
ORDER BY p.project_id, d.document_id;
