-- [setup] Начальная вместимость аудитории
UPDATE rooms
SET capacity = 30            -- Начальная вместимость аудитории
WHERE building = 'A'
  AND room_number = '101';


-- [A] Первое чтение на уровне READ COMMITTED
-- expect: value 30
BEGIN ISOLATION LEVEL READ COMMITTED; -- 5 Уровни изоляции в PostgreSQL:
-- READ UNCOMMITTED — чтение незавершённых данных, но в PostgreSQL работает как READ COMMITTED.
-- READ COMMITTED — чтение только сохранённых данных, используется по умолчанию.
-- REPEATABLE READ — повторяемое чтение, данные других транзакций не меняют наш снимок.
-- SERIALIZABLE — самый строгий уровень, результат как при последовательном выполнении транзакций.

SELECT capacity
FROM rooms
WHERE building = 'A'
  AND room_number = '101';   -- Первое чтение, вместимость 30


-- [B] Другой пользователь изменяет вместимость
BEGIN;

UPDATE rooms
SET capacity = 35            -- Второй пользователь меняет вместимость с 30 на 35
WHERE building = 'A'
  AND room_number = '101';

COMMIT;                      -- Сохраняет изменения


-- [A] Повторное чтение той же аудитории
-- expect: value 35
SELECT capacity              -- 6 Неповторяющееся чтение — один запрос внутри одной транзакции возвращает разные значения
FROM rooms                   -- Другой пользователь успел изменить и сохранить данные
WHERE building = 'A'
  AND room_number = '101';   -- Второе чтение уже 35, так как каждый запрос получает новый снимок данных

COMMIT;


-- [cleanup] Восстановление исходной вместимости
UPDATE rooms
SET capacity = 30
WHERE building = 'A'
  AND room_number = '101';