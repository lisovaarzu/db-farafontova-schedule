-- 1. Сколько тестовых аудиторий существует до транзакции?
-- expect: value 0
SELECT COUNT(*)              -- Подсчитываем количество записей (аудитория - корпус+кабинет)
FROM rooms                   
WHERE building = 'L4'        
  AND room_number = '401';   


-- 2. Что произойдёт, если в середине транзакции нарушить CHECK?
-- expect: error check
BEGIN;                       -- 1 начало транзакции - это группа операций, которые выполняются как единое целое.
--begin - , 
INSERT INTO rooms (building, room_number, capacity)
VALUES ('L4', '401', 20);    -- вместимость положительная

INSERT INTO rooms (building, room_number, capacity)
VALUES ('L4', '402', -5);    -- Ошибка CHECK: вместимость не может быть отрицательной

COMMIT;                      -- сохранение изменений транзакции, но из-за ошибки транзакция будет отменена
-- rollback - отменяет изменения текущей транзакции

-- 3. Остались ли изменения после ошибки? -- 2 Что означает ACID?
-- expect: same 1            
SELECT COUNT(*)              -- C (Consistency) — согласованность: данные должны соблюдать правила базы.
FROM rooms                   -- I (Isolation) — изолированность: параллельные транзакции не влияют друг на друга
WHERE building = 'L4'        -- D (Durability) — долговечность: сохранённые изменения не исчезают при сбое
  AND room_number = '401';   -- Результат 0: первая вставка тоже отменилась, Это пример атомарности (Atomicity)



-- 4. Может ли app_reader просматривать расписание?
-- expect: rows
SET ROLE app_reader;         -- Переключаемся на роль читателя

SELECT *
FROM v_schedule_details      -- Чтение через разрешённое представление, всего 5 записей
LIMIT 5;                     

RESET ROLE;                  -- Возвращаем исходную роль


-- 5. Может ли app_reader читать таблицу напрямую?
-- expect: error permission
SET ROLE app_reader;

SELECT *
FROM schedule_entries        -- Прямое чтение таблицы запрещено
LIMIT 5;                     -- Получаем permission denied

RESET ROLE;


-- 6. Может ли app_writer самостоятельно добавлять записи в таблицу?
-- expect: error permission
SET ROLE app_writer;         -- Переключаемся на роль пользователя записи

INSERT INTO rooms (building, room_number, capacity)
VALUES ('L4', '403', 30);    -- Прямая вставка запрещена

RESET ROLE;


-- 7. Может ли app_writer добавить занятие через безопасную функцию?
-- expect: rows
BEGIN;                       -- Начинаем тестовую транзакцию

SET ROLE app_writer;

SELECT add_schedule_lesson_safe(
    1, 1, 1, 1, 1, DATE '2026-12-02'
) AS new_entry_id;           -- Добавление через разрешённую безопасную функцию


-- 8. Появилось ли добавленное занятие в расписании?
-- expect: rows
SELECT entry_id, lesson_date, group_name, room_number
FROM v_schedule_details
WHERE lesson_date = DATE '2026-12-02'
  AND group_id = 1;          -- Проверяем, что занятие действительно добавилось


-- 9. Осталось ли тестовое занятие после отката?
-- expect: value 0
RESET ROLE;

ROLLBACK;                    

SELECT COUNT(*)
FROM schedule_entries
WHERE lesson_date = DATE '2026-12-02'
  AND group_id = 1;          -- Результат 0: тестовое занятие отменено