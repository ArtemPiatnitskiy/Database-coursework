-- ТРИГГЕР ВАЛИДАЦИИ role_permissions
-- Не даёт привязать к проектной роли разрешение из чужого проекта
-- (документ и роль должны быть в одном проекте) и запрещает UPDATE связки:
-- изменить право можно только через удаление старой связи и создание новой.
CREATE OR REPLACE FUNCTION trg_role_permissions_validate()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    v_role_project_id bigint;
    v_doc_project_id bigint;
BEGIN
    IF TG_OP = 'UPDATE' THEN -- системная переменная
        RAISE EXCEPTION 'Обновление role_permissions запрещено: удалите старую связь и создайте новую'
            USING ERRCODE = '23514';
    END IF;
	-- Узнаем проект роли
    SELECT project_id INTO v_role_project_id
    FROM project_roles
    WHERE role_id = NEW.role_id;
	-- Узнаем проект документа
    SELECT d.project_id INTO v_doc_project_id
    FROM permissions p
    JOIN documents d ON d.document_id = p.document_id
    WHERE p.permission_id = NEW.permission_id;

    IF v_role_project_id IS DISTINCT FROM v_doc_project_id THEN
        RAISE EXCEPTION 'Конфликт проектов: роль % (проект %) и разрешение % (проект %)',
            NEW.role_id, v_role_project_id, NEW.permission_id, v_doc_project_id
            USING ERRCODE = '23514';
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS role_permissions_validate_trg ON role_permissions;
CREATE TRIGGER role_permissions_validate_trg
    BEFORE INSERT OR UPDATE ON role_permissions
    FOR EACH ROW
    EXECUTE FUNCTION trg_role_permissions_validate();
