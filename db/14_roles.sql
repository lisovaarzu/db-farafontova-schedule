\getenv reader_password APP_READER_PASSWORD
\getenv writer_password APP_WRITER_PASSWORD
-- Берём пароли из переменных окружения (.env), чтобы не хранить их в коде.


CREATE ROLE app_reader       -- Создаём пользователя только для чтения
LOGIN PASSWORD :'reader_password';

CREATE ROLE app_writer       -- Создаём пользователя для записи
LOGIN PASSWORD :'writer_password'
IN ROLE app_reader;          -- Наследует права читателя


REVOKE ALL ON ALL TABLES IN SCHEMA public FROM PUBLIC; -- 9. REVOKE — забирает права у пользователей.
REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA public FROM PUBLIC; -- Запрещаем выполнение функций и процедур всем ролям по умолчанию.

GRANT CONNECT ON DATABASE app TO app_reader; -- GRANT — выдаёт права пользователям.
GRANT CONNECT ON DATABASE app TO app_writer; -- В данном случае разрешаем подключаться к базе app.


GRANT USAGE ON SCHEMA public TO app_reader; -- Разрешаем доступ к схеме public
GRANT USAGE ON SCHEMA public TO app_writer;


GRANT SELECT ON              -- 10. Почему приложение не должно подключаться под суперпользователем?
    v_schedule_details,      -- У суперпользователя практически неограниченные права.
    v_teacher_load,          -- При ошибке или взломе приложения можно удалить таблицы или испортить данные.
    mv_monthly_schedule      -- Поэтому даём только необходимые права (принцип минимальных привилегий).
TO app_reader;               -- Читателю разрешено читать только эти 3 представления


GRANT EXECUTE ON FUNCTION add_schedule_lesson_safe(
    integer,
    integer,
    integer,
    integer,
    integer,
    date
) TO app_writer;             -- Разрешаем добавлять занятия только через безопасную функцию, Прямое изменение таблиц запрещено