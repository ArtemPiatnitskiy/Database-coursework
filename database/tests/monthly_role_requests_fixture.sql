CREATE TEMP TABLE projects
    (LIKE public.projects INCLUDING CONSTRAINTS);
CREATE TEMP TABLE project_members
    (LIKE public.project_members INCLUDING CONSTRAINTS);
CREATE TEMP TABLE role_requests
    (LIKE public.role_requests INCLUDING CONSTRAINTS);

INSERT INTO projects(project_id, name) VALUES (1, 'Test project A'), (2, 'Test project B');
INSERT INTO project_members(member_id, employee_id, project_id) VALUES (1, 8, 1), (2, 9, 2);

INSERT INTO role_requests
    (request_id, member_id, role_id, status, submitted_at, reason,
     decided_at, decided_by_employee_id, decided_by_name, comment)
VALUES
    (1, 1, 10, 'approved', '2026-01-31 12:00:00+03', 'Cross-month decision',
     '2026-02-02 12:00:00+03', 1, 'Test admin', NULL),
    (2, 1, 11, 'pending', '2026-01-10 10:00:00+03', 'Still pending',
     NULL, NULL, NULL, NULL),
    (3, 1, 12, 'rejected', '2026-03-05 10:00:00+03', 'Rejected request',
     '2026-03-06 10:00:00+03', 1, 'Test admin', 'Rejected in test'),
    (4, 2, 20, 'approved', '2026-02-10 10:00:00+03', 'Other project',
     '2026-02-10 12:00:00+03', 1, 'Test admin', NULL),
    (5, 1, 13, 'approved', '2026-02-28 22:30:00+00', 'Month boundary',
     '2026-03-01 01:30:00+00', 1, 'Test admin', NULL),
    (6, 2, 21, 'rejected', '2026-01-05 10:00:00+03', 'Carried pending request',
     '2026-04-05 10:00:00+03', 1, 'Test admin', 'April decision');
