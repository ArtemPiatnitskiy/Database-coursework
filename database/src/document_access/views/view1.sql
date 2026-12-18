-- VIEW 1. Карточка проектных ролей: сколько документов роль читает и правит.
-- Бизнес-вопрос: как заполнены роли проекта и какие из них остались пустыми?
-- Межпроектные связки отсекаются (d.project_id = pr.project_id).
CREATE OR REPLACE VIEW v_project_role_overview AS
SELECT
    pr.project_id,
    p.name AS project_name,
    pr.role_id,
    pr.name AS role_name,
    count(DISTINCT d.document_id) FILTER (WHERE o.name = 'read') AS read_documents,
    count(DISTINCT d.document_id) FILTER (WHERE o.name = 'edit') AS edit_documents,
    count(DISTINCT d.document_id) AS accessible_documents
FROM project_roles pr
JOIN projects p ON p.project_id = pr.project_id
LEFT JOIN role_permissions rp ON rp.role_id = pr.role_id
LEFT JOIN permissions perm ON perm.permission_id = rp.permission_id
LEFT JOIN documents d
    ON d.document_id = perm.document_id
   AND d.project_id = pr.project_id
LEFT JOIN operations o
    ON o.operation_id = perm.operation_id
   AND d.document_id IS NOT NULL
GROUP BY pr.project_id, p.name, pr.role_id, pr.name;
-- Выводятся роли, у которых нет ни одного действующего права на документя своего проекта
SELECT *
FROM v_project_role_overview
WHERE accessible_documents = 0
ORDER BY project_id, role_id;
