CREATE ROLE schedule_group_1 NOLOGIN; -- Создаём роль первой группы без самостоятельного входа
CREATE ROLE schedule_group_2 NOLOGIN; -- Создаём роль второй группы

GRANT USAGE ON SCHEMA public
TO schedule_group_1, schedule_group_2; -- Разрешаем доступ к схеме public

GRANT SELECT ON schedule_entries
TO schedule_group_1, schedule_group_2; -- Разрешаем чтение таблицы расписания

ALTER TABLE schedule_entries
ENABLE ROW LEVEL SECURITY;   -- RLS — защита на уровне строк, определяет, какие записи может видеть пользователь

CREATE POLICY schedule_group_access -- Создаём политику доступа
ON schedule_entries          -- Для таблицы расписания
FOR SELECT                   -- При чтении данных
TO schedule_group_1, schedule_group_2 -- Для двух наших ролей
USING (                      -- Условие, по которому определяются доступные строки
    (current_user = 'schedule_group_1' AND group_id = 1) -- Первая группа видит только свои занятия
    OR
    (current_user = 'schedule_group_2' AND group_id = 2) -- Вторая группа видит только свои занятия
);