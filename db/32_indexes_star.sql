CREATE INDEX idx_schedule_teacher_2026
ON schedule_entries (teacher_id)
WHERE lesson_date < DATE '2027-01-01'; -- Частичный индекс — хранит только строки, подходящие под условие
                                       -- Индексируем только занятия до 2027 года, индекс занимает меньше места


CREATE INDEX idx_schedule_teacher_cover
ON schedule_entries (teacher_id, lesson_date)
INCLUDE (room_id);              -- Покрывающий индекс — хранит дополнительные колонки для получения данных без чтения таблицы
                                -- INCLUDE добавляет room_id, но не использует его как ключ поиска


VACUUM (ANALYZE) schedule_entries;    -- Обновляем карту видимости строк и статистику для Index Only Scan