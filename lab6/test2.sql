
BEGIN;
SET LOCAL search_path TO happy_time, public;

CREATE TEMP TABLE trigger_02_errors(
    test_number integer,
    error_code text,
    error_message text
) ON COMMIT DROP;

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    -7101, 
    venue_id, 
    manager_id, 
    'тест цены услуги', 
    CURRENT_DATE
FROM event 
ORDER BY event_id 
LIMIT 1;

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    -7102, 
    venue_id, 
    manager_id, 
    'другое мероприятие для скидки', 
    CURRENT_DATE
FROM event 
ORDER BY event_id DESC 
LIMIT 1;

INSERT INTO price_service(price_service_id, service_name, price)
VALUES
    (-7101, 'Тестовая услуга', 10000),
    (-7102, 'Другая тестовая услуга', 5000),
    (-7103, 'Услуга для проверки количества', 10000),
    (-7104, 'Услуга с дробной ценой', 0.29);

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    -7103, 
    venue_id, 
    manager_id, 
    'сравнение способов добавления', 
    CURRENT_DATE
FROM event 
ORDER BY event_id DESC 
LIMIT 1;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -7102,
    -7102,
    client_id,
    NULL,
    'основной',
    CURRENT_DATE,
    0
FROM client
ORDER BY client_id
LIMIT 1;

DO $$
DECLARE
    saved_price numeric;
    saved_total numeric;
    saved_count integer;
    accountant integer;
BEGIN
-- 1 услуга
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7201, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7201;
    IF saved_price IS DISTINCT FROM 10000 THEN
        RAISE EXCEPTION '1. ожидалась цена 10000, получено %', saved_price;
    END IF;
    RAISE NOTICE '1. одна единица, цена из таблицы: %', saved_price;
-- 2 услуги
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7202, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7202;
    IF saved_price IS DISTINCT FROM 9800 THEN
        RAISE EXCEPTION '2. ожидалась цена 9800, получено %', saved_price;
    END IF;
    RAISE NOTICE '2. вторая единица, цена из таблицы: %', saved_price;
--3 услуга
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7203, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7203;
    IF saved_price IS DISTINCT FROM 9700 THEN
        RAISE EXCEPTION '3. ожидалась цена 9700, получено %', saved_price;
    END IF;
    RAISE NOTICE '3. третья единица, цена из таблицы: %', saved_price;

-- сразу 6 услуг
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES
        (-7204, -7101, -7101, 'Тестовая услуга', true, 1),
        (-7205, -7101, -7101, 'Тестовая услуга', true, 1),
        (-7206, -7101, -7101, 'Тестовая услуга', true, 1),
        (-7207, -7101, -7101, 'Тестовая услуга', true, 1),
        (-7208, -7101, -7101, 'Тестовая услуга', true, 1),
        (-7209, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        COUNT(*) INTO saved_count
    FROM selected_service
    WHERE selected_service_id BETWEEN -7209 AND -7204;
    IF saved_count <> 6 THEN
        RAISE EXCEPTION '4. сохранены не все шесть строк';
    END IF;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE selected_service_id BETWEEN -7209 AND -7204
                  AND current_price <> CASE selected_service_id
                      WHEN -7204 THEN 9600
                      WHEN -7205 THEN 9500
                      WHEN -7206 THEN 9400
                      WHEN -7207 THEN 9300
                      WHEN -7208 THEN 9200
                      WHEN -7209 THEN 9100
                  END) THEN
        RAISE EXCEPTION '4. неправильные цены при множественной вставке';
    END IF;
    RAISE NOTICE '4. добавлено строк: %; сохранённые цены проверены', saved_count;

--10 услуга
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7210, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7210;
    IF saved_price IS DISTINCT FROM 9000 THEN
        RAISE EXCEPTION '5. ожидалась цена 9000, получено %', saved_price;
    END IF;
    RAISE NOTICE '5. десятая единица, цена из таблицы: %', saved_price;

--11 услуга
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7211, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7211;
    IF saved_price IS DISTINCT FROM 9000 THEN
        RAISE EXCEPTION '6. ожидалась цена 9000, получено %', saved_price;
    END IF;
    RAISE NOTICE '6. одиннадцатая единица, цена из таблицы: %', saved_price;

--добавить в другое меро
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7212, -7102, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7212;
    IF saved_price IS DISTINCT FROM 10000 THEN
        RAISE EXCEPTION '7. ожидалась цена 10000, получено %', saved_price;
    END IF;
    RAISE NOTICE '7. та же услуга в другом мероприятии, цена из таблицы: %', saved_price;


--добавить другую услугу
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7213, -7101, -7102, 'Другая тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7213;
    IF saved_price IS DISTINCT FROM 5000 THEN
        RAISE EXCEPTION '8. ожидалась цена 5000, получено %', saved_price;
    END IF;
    RAISE NOTICE '8. другая услуга в том же мероприятии, цена из таблицы: %', saved_price;


--изменение цены в прайсе и в меро
    UPDATE price_service
    SET price = 20000
    WHERE price_service_id = -7101;
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7214, -7101, -7101, 'Тестовая услуга', true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7214;
    IF saved_price IS DISTINCT FROM 18000 THEN
        RAISE EXCEPTION '9. ожидалась цена 18000, получено %', saved_price;
    END IF;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE selected_service_id = -7201 AND current_price <> 10000) THEN
        RAISE EXCEPTION '9. изменилась сохранённая цена прежнего заказа';
    END IF;
    RAISE NOTICE '9. после изменения прайса цена новой строки: %; прежняя цена сохранена', saved_price;

    BEGIN
    -- услуга не из прайса
        INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
        VALUES(-7299, -7101, -7199, 'Отсутствующая услуга', true, 1);
        RAISE EXCEPTION '10. отсутствующая услуга была добавлена';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Услуга % отсутствует в прайс-листе' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.trigger_02_errors(test_number, error_code, error_message)
        VALUES(10, SQLSTATE, SQLERRM);
        RAISE NOTICE '10. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE selected_service_id = -7299) THEN
        RAISE EXCEPTION '10. ошибочная строка сохранилась';
    END IF;

--моя услуга
    INSERT INTO selected_service(selected_service_id, event_id, service_name, current_price, is_standard, quantity)
    VALUES(-7215, -7101, 'Индивидуальная услуга', 1234.56, false, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7215;
    IF saved_price IS DISTINCT FROM 1234.56 THEN
        RAISE EXCEPTION '11. изменилась ручная цена индивидуальной услуги';
    END IF;
    RAISE NOTICE '11. индивидуальная услуга, ручная цена из таблицы: %', saved_price;


--неправильный ручной ввод цены для услуги из прайса
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, current_price, is_standard, quantity)
    VALUES(-7216, -7101, -7102, 'Другая тестовая услуга', 1, true, 1);
    SELECT 
        current_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7216;
    IF saved_price IS DISTINCT FROM 4900 THEN
        RAISE EXCEPTION '12. ожидалась цена 4900, получено %', saved_price;
    END IF;
    RAISE NOTICE '12. введённая цена 1 заменена; сохранённая цена: %', saved_price;


--услуги одной меткой
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7217, -7101, -7103, 'Услуга для проверки количества', true, 2);
    SELECT 
        current_price,
        total_price
        INTO saved_price, saved_total
    FROM selected_service
    WHERE selected_service_id = -7217;
    IF saved_price IS DISTINCT FROM 9900 OR saved_total IS DISTINCT FROM 19800 THEN
        RAISE EXCEPTION '13. ожидались средняя цена 9900 и сумма 19800, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '13. две единицы, средняя цена из таблицы: %, сумма: %', saved_price, saved_total;


-- сразу 3 
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7218, -7102, -7103, 'Услуга для проверки количества', true, 3);
    SELECT 
        current_price,
        total_price
        INTO saved_price, saved_total
    FROM selected_service
    WHERE selected_service_id = -7218;
    IF saved_price IS DISTINCT FROM 9833.33 OR saved_total IS DISTINCT FROM 29500 THEN
        RAISE EXCEPTION '14. ожидались средняя цена 9833.33 и сумма 29500, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '14. три единицы, средняя цена из таблицы: %, сумма: %', saved_price, saved_total;

--2+3
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7219, -7101, -7103, 'Услуга для проверки количества', true, 3);
    SELECT 
        current_price,
        total_price
        INTO saved_price, saved_total
    FROM selected_service
    WHERE selected_service_id = -7219;
    IF saved_price IS DISTINCT FROM 9600 OR saved_total IS DISTINCT FROM 28800 THEN
        RAISE EXCEPTION '15. ожидались средняя цена 9600 и сумма 28800, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '15. добавлено три единицы, средняя цена из таблицы: %, сумма: %', saved_price, saved_total;


--5+5
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7220, -7101, -7103, 'Услуга для проверки количества', true, 5);
    SELECT 
        current_price,
        total_price
        INTO saved_price, saved_total
    FROM selected_service
    WHERE selected_service_id = -7220;
    IF saved_price IS DISTINCT FROM 9200 OR saved_total IS DISTINCT FROM 46000 THEN
        RAISE EXCEPTION '16. ожидались средняя цена 9200 и сумма 46000, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '16. единицы с шестой по десятую, средняя цена из таблицы: %, сумма: %', saved_price, saved_total;


--10+5
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7221, -7101, -7103, 'Услуга для проверки количества', true, 5);
    SELECT 
        current_price,
        total_price
        INTO saved_price, saved_total
    FROM selected_service
    WHERE selected_service_id = -7221;
    IF saved_price IS DISTINCT FROM 9000 OR saved_total IS DISTINCT FROM 45000 THEN
        RAISE EXCEPTION '17. ожидались средняя цена 9000 и сумма 45000, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '17. пять единиц после десятой, средняя цена из таблицы: %, сумма: %', saved_price, saved_total;


--3+2+4
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES
        (-7222, -7102, -7103, 'Услуга для проверки количества', true, 2),
        (-7223, -7102, -7103, 'Услуга для проверки количества', true, 4);
    SELECT 
        COUNT(*) INTO saved_count
    FROM selected_service
    WHERE selected_service_id BETWEEN -7223 AND -7222;
    IF saved_count <> 2 THEN
        RAISE EXCEPTION '18. сохранены не обе строки';
    END IF;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE selected_service_id BETWEEN -7223 AND -7222
                  AND total_price <> CASE selected_service_id
                      WHEN -7222 THEN 19100
                      WHEN -7223 THEN 37000
                  END) THEN
        RAISE EXCEPTION '18. неправильно учтено количество при множественной вставке';
    END IF;
    SELECT 
        total_price INTO saved_total
    FROM selected_service
    WHERE selected_service_id = -7222;
    SELECT 
        total_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7223;
    RAISE NOTICE '18. суммы двух новых строк из таблицы: % и %', saved_total, saved_price;

--дроби
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7224, -7101, -7104, 'Услуга с дробной ценой', true, 3);
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES
        (-7225, -7102, -7104, 'Услуга с дробной ценой', true, 1),
        (-7226, -7102, -7104, 'Услуга с дробной ценой', true, 1),
        (-7227, -7102, -7104, 'Услуга с дробной ценой', true, 1);
    SELECT 
        total_price INTO saved_total
    FROM selected_service
    WHERE selected_service_id = -7224;
    SELECT 
        SUM(total_price) INTO saved_price
    FROM selected_service
    WHERE selected_service_id BETWEEN -7227 AND -7225;
    IF saved_total IS DISTINCT FROM 0.85 OR saved_price IS DISTINCT FROM 0.85 THEN
        RAISE EXCEPTION '19. ожидались суммы 0.85 и 0.85, получено %, %', saved_total, saved_price;
    END IF;
    RAISE NOTICE '19. фактическая сумма одной строки: %; фактическая сумма трёх строк: %', saved_total, saved_price;


--3 вс 1+2
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7228, -7103, -7103, 'Услуга для проверки количества', true, 1);
    INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
    VALUES(-7229, -7103, -7103, 'Услуга для проверки количества', true, 2);
    SELECT 
        SUM(total_price) INTO saved_total
    FROM selected_service
    WHERE selected_service_id IN (-7228, -7229);
    SELECT 
        total_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -7218;
    IF saved_total IS DISTINCT FROM 29500 OR saved_price IS DISTINCT FROM 29500 THEN
        RAISE EXCEPTION '20. ожидались суммы 29500 и 29500, получено %, %', saved_total, saved_price;
    END IF;
    RAISE NOTICE '20. сумма по схеме одна плюс две: %; сумма одной строки с тремя единицами: %', saved_total, saved_price;





--проверка на 0
    BEGIN
        INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
        VALUES(-7230, -7103, -7101, 'Нулевое количество', true, 0);
        RAISE EXCEPTION '21. нулевое количество не отклонено';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Количество услуги должно быть больше нуля' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.trigger_02_errors(test_number, error_code, error_message)
        VALUES(21, SQLSTATE, SQLERRM);
        RAISE NOTICE '21. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;


--колво больше 0
    BEGIN
        INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
        VALUES(-7231, -7103, -7101, 'Отрицательное количество', true, -2);
        RAISE EXCEPTION '23. отрицательное количество не отклонено';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Количество услуги должно быть больше нуля' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.trigger_02_errors(test_number, error_code, error_message)
        VALUES(22, SQLSTATE, SQLERRM);
        RAISE NOTICE '22. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;


--кол-во не указано
    BEGIN
        INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
        VALUES(-7232, -7103, -7101, 'Количество не указано', true, NULL);
        RAISE EXCEPTION '23. отсутствие количества не отклонено';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Количество услуги должно быть больше нуля' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.trigger_02_errors(test_number, error_code, error_message)
        VALUES(23, SQLSTATE, SQLERRM);
        RAISE NOTICE '23. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;


--множественная ошибка 
    BEGIN
        INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
        VALUES
            (-7233, -7103, -7101, 'Допустимая строка общей вставки', true, 1),
            (-7234, -7103, -7101, 'Ошибочная строка общей вставки', true, 0);
        RAISE EXCEPTION '24. ошибочная множественная вставка не отклонена';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Количество услуги должно быть больше нуля' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.trigger_02_errors(test_number, error_code, error_message)
        VALUES(24, SQLSTATE, SQLERRM);
        RAISE NOTICE '24. ожидаемая ошибка общей вставки [%]: %', SQLSTATE, SQLERRM;
    END;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE selected_service_id IN (-7230, -7231, -7232, -7233, -7234)) THEN
        RAISE EXCEPTION 'Ошибочные строки или часть отклонённой вставки сохранились';
    END IF;
END;
$$;

SELECT 
    selected_service_id,
    event_id,
    price_service_id,
    current_price,
    quantity,
    total_price
FROM selected_service
WHERE selected_service_id BETWEEN -7299 AND -7201
ORDER BY selected_service_id DESC;

SELECT 
    test_number AS "Тест",
    error_code AS "Код ошибки",
    error_message AS "Сообщение PostgreSQL"
FROM pg_temp.trigger_02_errors
ORDER BY test_number;

SELECT 
    19 AS "Тест",
    CASE
        WHEN ss.selected_service_id = -7224 THEN 'Три единицы одной строкой'
        ELSE 'Три строки по одной единице'
    END AS "Способ добавления",
    COUNT(*) AS "Строк",
    SUM(ss.quantity) AS "Количество",
    MAX(ps.price) AS "Цена по прайсу",
    SUM(ss.total_price) AS "Фактическая сумма"
FROM selected_service AS ss
JOIN price_service AS ps
  ON ps.price_service_id = ss.price_service_id
WHERE ss.selected_service_id BETWEEN -7227 AND -7224
GROUP BY CASE
    WHEN ss.selected_service_id = -7224 THEN 'Три единицы одной строкой'
    ELSE 'Три строки по одной единице'
END
ORDER BY "Строк";

ROLLBACK;
