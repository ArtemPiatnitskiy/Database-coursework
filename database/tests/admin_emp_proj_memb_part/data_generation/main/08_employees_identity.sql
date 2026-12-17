-- Явные ID не продвигают identity; следующий INSERT должен получить 40001.
SELECT setval(pg_get_serial_sequence('employees', 'employee_id'), 40000);
