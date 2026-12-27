-- 1. Сколько занятий в расписании?
-- expect: value 101020
SELECT COUNT(*) FROM schedule_entries;


-- 2. Занятия преподавателя ДО индекса
-- expect: plan seq
BEGIN;

DROP INDEX idx_schedule_teacher_date;
DROP INDEX idx_schedule_teacher_cover; -- Временно удаляем оба подходящих индекса

EXPLAIN ANALYZE                     -- 4 EXPLAIN показывает план и стоимость,
                                    -- EXPLAIN ANALYZE выполняет запрос и показывает реальное время.
SELECT id, lesson_date, room_id
FROM schedule_entries               -- 1 Без индекса база последовательно читает страницы таблицы по 8 КБ.
WHERE teacher_id = 5;

ROLLBACK;                           -- Возвращаем оба индекса


-- 3. Занятия преподавателя ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE
SELECT id, lesson_date, room_id
FROM schedule_entries               -- 5 Seq Scan — полный перебор таблицы.
                                    -- Index Scan — поиск нужных строк через индекс.
WHERE teacher_id = 5;


-- 4. Занятия в определённой аудитории ДО индекса
-- expect: plan seq
BEGIN;

DROP INDEX idx_schedule_room;

EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE room_id = 5;                  -- Все занятия пятой аудитории

ROLLBACK;


-- 5. Занятия в определённой аудитории ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE room_id = 5;                  -- Поиск через индекс аудитории


-- 6. Занятия группы по определённой дисциплине ДО индекса
-- expect: plan seq
BEGIN;

DROP INDEX idx_schedule_group_discipline;

EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE group_id = 3
  AND discipline_id = 3;           -- Поиск одновременно по группе и дисциплине

ROLLBACK;


-- 7. Занятия группы по определённой дисциплине ПОСЛЕ индекса
-- expect: plan index
EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE group_id = 3
  AND discipline_id = 3;           -- Используем составной индекс


-- 8. Когда индекс не помогает?
-- expect: plan seq
EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE room_id > 0;                 -- 8 Индекс не используется, если подходит большая часть строк,
                                   -- таблица маленькая, используется функция без функционального индекса
                                   -- или поиск по середине строки LIKE '%текст%'
                                   -- Здесь подходят все аудитории, полный перебор дешевле


-- 9. Сколько места занимает таблица расписания и её индексы?
-- expect: rows
SELECT
    pg_size_pretty(pg_table_size('schedule_entries')) AS table_size,    -- Размер таблицы
    pg_size_pretty(pg_indexes_size('schedule_entries')) AS indexes_size, -- Размер всех индексов
    pg_size_pretty(pg_total_relation_size('schedule_entries')) AS total_size; -- Общий размер


-- 10. Сколько места занимает каждый индекс?
-- expect: rows
SELECT
    indexrelname AS index_name,
    pg_size_pretty(pg_relation_size(indexrelid)) AS index_size
FROM pg_stat_user_indexes
WHERE relname = 'schedule_entries'
ORDER BY pg_relation_size(indexrelid) DESC;


-- 11. Используется ли частичный индекс?
-- expect: plan idx_schedule_teacher_2026
EXPLAIN ANALYZE
SELECT *
FROM schedule_entries
WHERE teacher_id = 5
  AND lesson_date < DATE '2027-01-01'; -- Условие запроса соответствует условию частичного индекса


-- 12. Используется ли покрывающий индекс?
-- expect: plan only
EXPLAIN ANALYZE
SELECT teacher_id, lesson_date, room_id -- Все необходимые колонки содержатся в покрывающем индексе
FROM schedule_entries
WHERE teacher_id = 5
  AND lesson_date >= DATE '2027-01-01'
ORDER BY lesson_date
LIMIT 20;                             -- Index Only Scan — получение данных непосредственно из индекса
                                      -- Heap Fetches = 0 означает, что обращений к строкам таблицы не было


-- 13. Поиск консультаций через LIKE
-- expect: plan seq
EXPLAIN ANALYZE
SELECT *
FROM schedule_descriptions
WHERE description LIKE '%Консультация%'; -- LIKE ищет совпадение символов, выполняется полный перебор


-- 14. Полнотекстовый поиск консультаций через GIN
-- expect: plan idx_schedule_description_gin
EXPLAIN ANALYZE
SELECT *
FROM schedule_descriptions
WHERE to_tsvector('russian', description)
      @@ plainto_tsquery('russian', 'Консультация');
      -- plainto_tsquery преобразует поисковый запрос в лексемы
      -- @@ проверяет соответствие текста поисковому запросу
      -- GIN находит нужные записи по словам, не перебирая всю таблицу


-- 15. Размеры таблицы описаний и её индексов
-- expect: rows
SELECT
    pg_size_pretty(pg_table_size('schedule_descriptions')) AS table_size,
    pg_size_pretty(pg_indexes_size('schedule_descriptions')) AS indexes_size,
    pg_size_pretty(pg_relation_size('idx_schedule_description_gin')) AS gin_size;