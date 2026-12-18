-- Diagnostic for the stress dataset. Run separately in psql.
-- Both calls should succeed once cascading revocation is integrated.
\set ON_ERROR_STOP off
BEGIN ISOLATION LEVEL SERIALIZABLE;
SELECT remove_project_member(2, 1, 15);
ROLLBACK;

BEGIN ISOLATION LEVEL SERIALIZABLE;
SET LOCAL app.role_assignment_basis = 'Проверка каскада';
SELECT remove_project_member(2, 1, 15);
ROLLBACK;
\set ON_ERROR_STOP on
