-- [setup] Подготовка двух пар с пересекающимся временем
DELETE FROM schedule_entries
WHERE lesson_date = DATE '2026-12-03'
  AND room_id = 1
  AND pair_slot_id IN (9, 10);

UPDATE pair_slots
SET starts_at = TIME '19:30',
    ends_at = TIME '20:50'
WHERE pair_number = 10;      -- Создаём такое же пересечение пар, как в race.sql


-- [A] Первый пользователь добавляет занятие через безопасную функцию
BEGIN;

SELECT add_schedule_lesson_safe( -- Вместо обычного INSERT используем безопасную функцию
    1, 1, 1, 1, 9, DATE '2026-12-03'
) AS new_entry_id;           -- Первый пользователь блокирует аудиторию и добавляет занятие


-- [B] Второй пользователь ждёт освобождения блокировки
-- expect: blocked
-- expect: error "уже занята"
BEGIN;

SELECT add_schedule_lesson_safe(
    2, 2, 2, 1, 10, DATE '2026-12-03'
) AS new_entry_id;           -- Второй пользователь пытается занять ту же аудиторию, но вынужден ждать


-- [A] Первый пользователь сохраняет изменения
COMMIT;                      -- Сохраняем первое занятие и освобождаем блокировку
-- Второй пользователь продолжает работу, но триггер теперь видит первое занятие и выдаёт ошибку.


-- [B] Второй пользователь отменяет неудачную транзакцию
ROLLBACK;                    -- Второе занятие не добавляется


-- [check] Нет ли пересекающихся занятий в одной аудитории?
-- expect: true
SELECT NOT EXISTS (
    SELECT 1
    FROM schedule_entries a
    JOIN schedule_entries b
        ON a.id < b.id
       AND a.room_id = b.room_id
       AND a.lesson_date = b.lesson_date
    JOIN pair_slots pa ON pa.id = a.pair_slot_id
    JOIN pair_slots pb ON pb.id = b.pair_slot_id
    WHERE a.room_id = 1
      AND a.lesson_date = DATE '2026-12-03'
      AND pa.starts_at < pb.ends_at
      AND pb.starts_at < pa.ends_at
) AS no_conflicts;           -- TRUE — конфликтов нет, бизнес-правило соблюдено


-- [cleanup] Удаление тестовых занятий и восстановление времени
DELETE FROM schedule_entries
WHERE lesson_date = DATE '2026-12-03'
  AND room_id = 1
  AND pair_slot_id IN (9, 10);

UPDATE pair_slots
SET starts_at = TIME '20:30',
    ends_at = TIME '21:50'
WHERE pair_number = 10;