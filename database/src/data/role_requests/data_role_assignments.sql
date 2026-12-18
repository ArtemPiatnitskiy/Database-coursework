BEGIN;

INSERT INTO role_assignments (
    assignment_id, member_id, role_id, assigned_at, source_request_id
)
OVERRIDING SYSTEM VALUE
VALUES
    (1, 6, 10001, '2026-12-06 10:15:00+03:00', 2),
    (2, 9, 10001, '2026-12-07 14:00:00+03:00', 5),
    (3, 111, 10003, '2026-12-10 09:00:00+03:00', 9),
    (4, 114, 10003, '2026-12-10 10:00:00+03:00', NULL),
    (5, 13, 10002, '2026-12-08 10:00:00+03:00', NULL);

SELECT setval(pg_get_serial_sequence('role_assignments', 'assignment_id'),
              (SELECT max(assignment_id) FROM role_assignments));

COMMIT;