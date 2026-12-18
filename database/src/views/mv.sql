-- MATERIALIZED VIEW. Помесячная динамика изменений состава ролей по каждому проекту.
-- Показывает, в каких проектах матрица доступа уже устоялась (нули),
-- а в каких права продолжают массово выдавать и отзывать из месяца в месяц
DROP MATERIALIZED VIEW IF EXISTS mv_project_monthly_permission_churn;

CREATE MATERIALIZED VIEW mv_project_monthly_permission_churn AS
WITH audit_with_project AS (
    SELECT
        date_trunc('month', a.changed_at AT TIME ZONE 'Europe/Moscow')::date AS month_start,
        coalesce(pr.project_id, d.project_id) AS project_id,
        a.action,
        a.role_id,
        a.document_id,
        a.actor_employee_id
    FROM role_permission_audit a
    LEFT JOIN project_roles pr ON pr.role_id = a.role_id -- пытаемся найти проект в его ролях
    LEFT JOIN documents d ON d.document_id = a.document_id -- если роль удалили, то ищем через документ
    WHERE coalesce(pr.project_id, d.project_id) IS NOT NULL -- если все удалено - отбрасываем запись
),
bounds AS (
    SELECT
        coalesce(
            min(month_start),
            date_trunc('month', CURRENT_TIMESTAMP AT TIME ZONE 'Europe/Moscow')::date
        ) AS min_month,
        coalesce(
            max(month_start),
            date_trunc('month', CURRENT_TIMESTAMP AT TIME ZONE 'Europe/Moscow')::date
        ) AS max_month -- если таблица аудита пуста, то подставляем текущую дату
    FROM audit_with_project
),
months AS (
    SELECT gs::date AS month_start
    FROM bounds b -- сетка месяцев, чтобы не было дыр, когда в проекте ничего не менялось
    CROSS JOIN LATERAL generate_series(b.min_month, b.max_month, interval '1 month') AS gs
	-- Функция создает таблицу из одного столбца
	-- С LATERAL функция может обращаться к колонкам таблицы слева
),
monthly_agg AS (
    SELECT
        project_id,
        month_start,
        count(*) AS total_events,
        count(*) FILTER (WHERE action = 'grant') AS grant_count,
        count(*) FILTER (WHERE action = 'revoke') AS revoke_count,
        count(DISTINCT role_id) AS touched_roles,
        count(DISTINCT document_id) AS touched_documents,
        count(DISTINCT actor_employee_id) AS active_actors
    FROM audit_with_project
    GROUP BY project_id, month_start
)
SELECT
    p.project_id,
    p.name AS project_name,
    m.month_start,
    coalesce(ma.total_events, 0) AS total_events,
    coalesce(ma.grant_count, 0) AS grant_count,
    coalesce(ma.revoke_count, 0) AS revoke_count,
    coalesce(ma.touched_roles, 0) AS touched_roles,
    coalesce(ma.touched_documents, 0) AS touched_documents,
    coalesce(ma.active_actors, 0) AS active_actors,
    coalesce(ma.total_events, 0) - lag(coalesce(ma.total_events, 0)) OVER (
        PARTITION BY p.project_id
        ORDER BY m.month_start
    ) AS events_mom_delta
FROM projects p
CROSS JOIN months m
LEFT JOIN monthly_agg ma
    ON ma.project_id = p.project_id
   AND ma.month_start = m.month_start
WITH DATA; -- наполнить представление данными в момент создания
-- Индекс ускоряет выборку по конкретному проекту и позволяет обновлять
-- данные в фоне без блокировки чтения.
CREATE UNIQUE INDEX mv_project_monthly_permission_churn_key_idx 
    ON mv_project_monthly_permission_churn (project_id, month_start);
-- Выводит информацию по месяцам по первому проекту
SELECT *
FROM mv_project_monthly_permission_churn
WHERE project_id = 1
ORDER BY month_start;
