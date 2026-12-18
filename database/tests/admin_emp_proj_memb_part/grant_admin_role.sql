BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
,                       full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
,                       'Проверка: суперадминистратор'
),
                      (
	-2
                      , 'Проверка: системный администратор'
),
                      (
	-3
                      , 'Проверка: получатель проектной роли'
),
                      (
	-4
                      , 'Проверка: второй получатель проектной роли'
),
                      (
	-5
                      , 'Проверка: получатель системной роли'
),
                      (
	-6
                      , 'Проверка: получатель роли суперадминистратора'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
, employee_id
, project_id
) OVERRIDING SYSTEM VALUE
VALUES                      (
	-1
, -3
, -1
),                          (
	-2
, -4
, -1
),                          (
	-3
, -2
, -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
, employee_id
, admin_role_id
, project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
, -1
, 3
, NULL
), (
	-2
, -2
, 2
, NULL
);

SELECT grant_admin_role(-2, -3, 'project_admin', -1);
SELECT grant_admin_role(-1, -4, 'project_admin', -1);
SELECT grant_admin_role(-1, -5, 'system_admin');
SELECT grant_admin_role(-1, -6, 'superadmin');
SELECT grant_admin_role(-2, -2, 'project_admin', -1);

ROLLBACK;



BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   2
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin');

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   2
,   NULL
);

SELECT grant_admin_role(-1, -2, 'superadmin');

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
, employee_id
, project_id
) OVERRIDING SYSTEM VALUE
VALUES                      (
	-1
, -1
, -1
),                          (
	-2
, -2
, -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   1
,   -1
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

SELECT grant_admin_role(-6, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'unknown_admin');

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin');

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'superadmin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -6, 'system_admin');

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO projects (
	project_id
,   name
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   'Проверка выдачи административных полномочий'
);

INSERT INTO project_members (
	member_id
,   employee_id
,   project_id
) OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -2
,   -1
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'project_admin', -1);
SELECT grant_admin_role(-1, -2, 'project_admin', -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (
	employee_id
, full_name
) OVERRIDING SYSTEM VALUE
VALUES                (
	-1
, 'Проверка: автор назначения'
),                    (
	-2
, 'Проверка: получатель назначения'
);

INSERT INTO admin_assignments
(
	admin_assignment_id
,   employee_id
,   admin_role_id
,   project_id
)
	OVERRIDING SYSTEM VALUE
VALUES (
	-1
,   -1
,   3
,   NULL
);

SELECT grant_admin_role(-1, -2, 'system_admin');
SELECT grant_admin_role(-1, -2, 'superadmin');

ROLLBACK;
