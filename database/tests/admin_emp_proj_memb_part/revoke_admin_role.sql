BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: суперадминистратор'),
       (-2, 'Проверка: системный администратор'),
       (-3, 'Проверка: получатель проектной роли'),
       (-4, 'Проверка: получатель системной роли'),
       (-5, 'Проверка: получатель роли суперадминистратора'),
       (-6, 'Проверка: второй получатель проектной роли');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -3, -1), (-2, -6, -1), (-3, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL), (-2, -2, 2, NULL),
       (-3, -3, 1, -1), (-4, -4, 2, NULL),
       (-5, -5, 3, NULL), (-6, -6, 1, -1), (-7, -2, 1, -1);

CALL revoke_admin_role(-1, -3);
CALL revoke_admin_role(-1, -4);
CALL revoke_admin_role(-1, -5);
CALL revoke_admin_role(-2, -6);
CALL revoke_admin_role(-2, -7);

SELECT * FROM admin_assignments
WHERE admin_assignment_id BETWEEN -7 AND -1
ORDER BY admin_assignment_id;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: суперадминистратор');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

CALL revoke_admin_role(-1, -1);
SELECT * FROM admin_assignments WHERE admin_assignment_id = -1;

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 2, NULL);

CALL revoke_admin_role(-1, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 3, NULL);

CALL revoke_admin_role(-1, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 1, -1);

CALL revoke_admin_role(-1, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -1, -1), (-2, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 1, -1), (-2, -2, 1, -1);

CALL revoke_admin_role(-1, -1);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

CALL revoke_admin_role(-1, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

CALL revoke_admin_role(-6, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

CALL revoke_admin_role(-1, -8);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL), (-2, -2, 1, -1);

CALL revoke_admin_role(-1, -2);
CALL revoke_admin_role(-1, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 3, NULL);

CALL revoke_admin_role(-1, NULL);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO projects (project_id, name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка отзыва административных полномочий');

INSERT INTO project_members (member_id, employee_id, project_id) OVERRIDING SYSTEM VALUE
VALUES (-1, -2, -1);

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-2, -2, 1, -1);

CALL revoke_admin_role(NULL, -2);

ROLLBACK;

BEGIN;
SET LOCAL app.actor_employee_id = '-1';

INSERT INTO employees (employee_id, full_name) OVERRIDING SYSTEM VALUE
VALUES (-1, 'Проверка: автор отзыва'), (-2, 'Проверка: получатель назначения');

INSERT INTO admin_assignments
    (admin_assignment_id, employee_id, admin_role_id, project_id)
OVERRIDING SYSTEM VALUE
VALUES (-1, -1, 2, NULL), (-2, -2, 2, NULL);

CALL revoke_admin_role(-1, -1);

ROLLBACK;
