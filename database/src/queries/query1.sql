-- Документы, к которым не выдан доступ ни одной роли.
-- Показывает два разных случая:
--1) у документа вообще нет строк в permissions
--2) строки permissions есть, но ни одна роль не получила ни одного из них
SELECT
    d.project_id,
    d.document_id,
    d.name AS document_name,
    (d.content = '') AS is_empty_draft,
    count(p.permission_id) AS defined_permissions,
    CASE
        WHEN count(p.permission_id) = 0 THEN 'Нет записей в permissions'
        ELSE 'Есть permissions, но не выданы ни одной роли'
    END AS gap_reason
FROM documents d
LEFT JOIN permissions p ON p.document_id = d.document_id
GROUP BY d.project_id, d.document_id, d.name, d.content
HAVING NOT EXISTS (
    SELECT 1
    FROM permissions p2
    JOIN role_permissions rp ON rp.permission_id = p2.permission_id
    WHERE p2.document_id = d.document_id
)
ORDER BY d.project_id, d.document_id;
