-- Контрольный набор месячного отчёта. Отдельное подключение,
-- BEGIN перед загрузкой, ROLLBACK после проверки; только временные таблицы.
-- Месяцы проверяются по Europe/Moscow. Статусы — снимок после 5 апреля 2026.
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
    -- Подача в январе, одобрение в феврале: два разных месяца событий.
    (1, 1, 10, 'approved', '2026-01-31 12:00:00+03', 'Cross-month decision',
     '2026-02-02 12:00:00+03', 1, 'Test admin', NULL),
    -- Ожидающая заявка переносится через все последующие месяцы.
    (2, 1, 11, 'pending', '2026-01-10 10:00:00+03', 'Still pending',
     NULL, NULL, NULL, NULL),
    (3, 1, 12, 'rejected', '2026-03-05 10:00:00+03', 'Rejected request',
     '2026-03-06 10:00:00+03', 1, 'Test admin', 'Rejected in test'),
    (4, 2, 20, 'approved', '2026-02-10 10:00:00+03', 'Other project',
     '2026-02-10 12:00:00+03', 1, 'Test admin', NULL),
    -- По UTC подача в феврале, по Москве — уже в марте.
    (5, 1, 13, 'approved', '2026-02-28 22:30:00+00', 'Month boundary',
     '2026-03-01 01:30:00+00', 1, 'Test admin', NULL),
    -- В марте проекта B нет событий, но остаток ожидающих равен 1.
    (6, 2, 21, 'rejected', '2026-01-05 10:00:00+03', 'Carried pending request',
     '2026-04-05 10:00:00+03', 1, 'Test admin', 'April decision');

-- Ожидаемые показатели (submitted, approved, rejected, pending, avg):
-- Январь / A: 2, 0, 0, 2, NULL; B: 1, 0, 0, 1, NULL.
-- Февраль / A: 0, 1, 0, 1, 2 days; B: 1, 1, 0, 1, 02:00:00.
-- Март / A: 2, 1, 1, 1, 13:30:00; B: 0, 0, 0, 1, NULL.
-- Апрель / A: 0, 0, 0, 1, NULL; B: 0, 0, 1, 0, 90 days.
