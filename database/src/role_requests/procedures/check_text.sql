CREATE OR REPLACE PROCEDURE check_text(
    p_text text,
    p_arg text
)
LANGUAGE plpgsql
AS $$
    BEGIN
        IF BTRIM(p_text) = '' THEN
            RAISE EXCEPTION '% не может быть пустой строкой', p_arg;
        end if;

        IF (char_length(p_text) > 2000) THEN
            RAISE EXCEPTION 'Слишком большая длина %/2000', char_length(p_text);
        end if;
    end;
$$;
