-- [setup] Начальная вместимость аудитории
UPDATE rooms
SET capacity = 30
WHERE building = 'A'
  AND room_number = '101';


-- [A] Первое чтение на уровне REPEATABLE READ
-- expect: value 30
BEGIN ISOLATION LEVEL REPEATABLE READ; -- Используем один снимок данных на всю транзакцию

SELECT capacity
FROM rooms
WHERE building = 'A'
  AND room_number = '101';   -- Первое чтение 30, создаётся снимок данных


-- [B] Другой пользователь изменяет вместимость
BEGIN;

UPDATE rooms                 -- 8 Чтение не блокирует запись благодаря MVCC (многоверсионность данных).
SET capacity = 35            -- При изменении строки создаётся новая версия, старая остаётся доступна читателю.
WHERE building = 'A'         -- Один пользователь читает старую версию, другой работает с новой.
  AND room_number = '101';

COMMIT;                      -- Второй пользователь спокойно сохраняет изменения, не дожидаясь первого


-- [A] Повторное чтение той же аудитории
-- expect: value 30
SELECT capacity
FROM rooms
WHERE building = 'A'
  AND room_number = '101';   -- Второе чтение тоже 30, так как используем прежний снимок данных

COMMIT;                      -- После завершения новая транзакция сможет увидеть значение 35


-- [cleanup] Восстановление исходной вместимости
UPDATE rooms
SET capacity = 30
WHERE building = 'A'
  AND room_number = '101';