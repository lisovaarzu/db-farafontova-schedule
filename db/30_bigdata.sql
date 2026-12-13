BEGIN;

SET session_replication_role = replica; -- Временно отключаем триггеры для ускорения массовой вставки

WITH generated AS (
    SELECT
        ((n - 1) % 10) + 1 AS group_id,           -- Распределяем занятия между 10 группами
        (((n - 1) / 10) % 6) + 1 AS pair_slot_id, -- Распределяем по 6 пар в день
        DATE '2027-01-01' + ((n - 1) / 60)::integer AS lesson_date
    FROM generate_series(1, 100000) AS g(n)     -- 10. Как быстро создать 100 000 строк?
                                                -- Используем один INSERT SELECT с generate_series,
                                                -- база генерирует и вставляет все строки внутри сервера, без отдельных запросов
)
INSERT INTO schedule_entries (
    group_id,
    discipline_id,
    teacher_id,
    room_id,
    pair_slot_id,
    lesson_date
)
SELECT
    group_id,
    group_id,
    group_id,
    group_id,
    pair_slot_id,
    lesson_date
FROM generated;              -- Вставляем все 100 000 занятий одним запросом

RESET session_replication_role; -- Включаем триггеры обратно


INSERT INTO schedule_entries_history (
    schedule_entry_id,
    operation,
    old_row,
    new_row
)
SELECT
    se.id,
    'INSERT',
    NULL,
    to_jsonb(se)
FROM schedule_entries se
WHERE se.lesson_date >= DATE '2027-01-01';
-- Заполняем историю новых занятий, так как триггер был отключён


REFRESH MATERIALIZED VIEW mv_monthly_schedule; -- Обновляем материализованное представление из ЛР3

COMMIT;

VACUUM (ANALYZE) schedule_entries; -- VACUUM обновляет карту видимости, ANALYZE собирает статистику для планировщика
VACUUM (ANALYZE) schedule_entries_history;