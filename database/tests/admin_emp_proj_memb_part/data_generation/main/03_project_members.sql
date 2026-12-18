-- 5*2000 + 15*1000 + 50*400 + 100*180 + 20*100 = 65000.
-- Проекты 191..200 пусты; сотрудники 1 и 2 глобальные администраторы без участия.
-- Сначала каждому из 39998 остальных сотрудников одно участие, затем 25002 второе.
WITH memberships AS (
    SELECT p.project_id,
           row_number() OVER (ORDER BY p.project_id, n) AS number
    FROM projects p
    CROSS JOIN LATERAL generate_series(
        1, CASE WHEN p.project_id <= 5 THEN 2000
                WHEN p.project_id <= 20 THEN 1000
                WHEN p.project_id <= 70 THEN 400
                WHEN p.project_id <= 170 THEN 180
                WHEN p.project_id <= 190 THEN 100 ELSE 0 END
    ) AS n
)
INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
SELECT number, 3 + ((number - 1) % 39998), project_id
FROM memberships
ORDER BY number;
