-- Шаг 1. Одна строка заявки на каждое участие в каждом году.
-- cycle = 1..5 означает 2022..2026. Число 17 перемешивает даты через остаток от деления.
-- Первые четыре дня оставлены для начальной настройки ролей.
-- 335/345 ограничивают день подачи так, чтобы осталось время на решение и отзыв.
CREATE TEMP TABLE seed_requests ON COMMIT DROP AS
SELECT (m.member_id - 1) * config.years + cycle AS request_id,
       m.member_id, m.employee_id, m.project_id, (m.project_id - 1) * 3 + 2 AS role_id,
       cycle, config.years, (m.member_id + cycle - 1) % 20 AS decision_number,
       period.starts_at + (cycle - 1) * interval '1 year'
           + (4 + (m.member_id * 17) % CASE WHEN cycle = config.years THEN 335 ELSE 345 END) * interval '1 day'
           + interval '9 hours' AS submitted_at,
       NULL::text AS status, NULL::timestamptz AS decided_at, NULL::timestamptz AS revoked_at
FROM seed_members m CROSS JOIN seed_config config CROSS JOIN seed_period period
CROSS JOIN LATERAL generate_series(1, config.years) cycle;

-- Шаг 2. На 20 случаев: 17 одобрений, остальные — отказ или ожидание в последнем году.
UPDATE seed_requests
SET status = CASE WHEN decision_number < 17 THEN 'approved'
                  WHEN cycle = years AND decision_number = 19 THEN 'pending'
                  ELSE 'rejected' END;

-- Шаг 3. Ожидающие заявки поданы в последние две недели перед датой среза.
UPDATE seed_requests
SET submitted_at = period.ends_at - interval '14 days'
                   + (member_id % 13) * interval '1 day' + interval '10 hours'
FROM seed_period period WHERE status = 'pending';

-- Шаг 4. Рассмотрение занимает от одного до трёх дней.
UPDATE seed_requests SET decided_at = submitted_at + (1 + member_id % 3) * interval '1 day'
WHERE status <> 'pending';

-- Шаг 5. Все прошлые выдачи и часть выдач 2026 года отозваны.
-- 20 дней — условная длительность задачи в тестовом сценарии.
-- LEAST не позволяет сформировать отзыв после даты среза.
UPDATE seed_requests
SET revoked_at = least(decided_at + interval '20 days', period.ends_at - interval '2 days')
FROM seed_period period
WHERE status = 'approved' AND (cycle < years OR member_id % 2 = 0);

-- Шаг 6. Перенос в предметную таблицу. Решение принимает администратор проекта
-- или системный администратор, если своего администратора у проекта нет.
INSERT INTO role_requests (
    request_id, member_id, role_id, status, submitted_at, reason,
    decided_at, decided_by_employee_id, decided_by_name, comment
) OVERRIDING SYSTEM VALUE
SELECT r.request_id, r.member_id, r.role_id, r.status, r.submitted_at,
       'Работа с документами проекта',
       r.decided_at,
       CASE WHEN r.status <> 'pending' THEN actor.employee_id END,
       CASE WHEN r.status <> 'pending' THEN actor.full_name END,
       CASE WHEN r.status = 'approved' THEN 'Согласовано для выполнения задач'
            WHEN r.status = 'rejected' THEN 'Роль не требуется для текущих задач' END
FROM seed_requests r JOIN seed_projects p USING (project_id)
LEFT JOIN seed_admins admin ON admin.project_id = r.project_id
    AND admin.slot = 1 + r.member_id % greatest(p.admin_count, 1)
JOIN employees actor ON actor.employee_id = coalesce(admin.employee_id, 2)
ORDER BY r.request_id;
