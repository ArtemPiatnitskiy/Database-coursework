BEGIN;

DELETE FROM role_assignments
WHERE assignment_id IN (1, 2, 3, 4, 5);

COMMIT;
