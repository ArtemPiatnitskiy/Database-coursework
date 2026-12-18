SET client_encoding = 'UTF8';

BEGIN;

SELECT set_config('app.audit_maintenance', 'on', true);

DELETE FROM role_permissions
WHERE role_id IN (
    SELECT role_id FROM project_roles WHERE project_id BETWEEN 1 AND 20
);

DELETE FROM permissions
WHERE document_id IN (
    SELECT document_id FROM documents WHERE project_id BETWEEN 1 AND 20
);

DELETE FROM documents
WHERE project_id BETWEEN 1 AND 20;

DELETE FROM project_roles
WHERE project_id BETWEEN 1 AND 20;

COMMIT;
