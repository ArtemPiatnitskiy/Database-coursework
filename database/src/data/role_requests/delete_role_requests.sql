-- Выполнять после delete_role_assignments.sql.
-- По существующей схеме удаление заявки также каскадно удалит назначения,
-- у которых source_request_id ссылается на неё. История аудита сохраняется.
BEGIN;

DELETE FROM role_requests
WHERE request_id IN (1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12);

COMMIT;
