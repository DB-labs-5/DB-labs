

BEGIN;
SET LOCAL search_path TO happy_time, public;

CREATE TEMP TABLE procedure_03_errors(
    test_number integer,
    error_code text,
    error_message text
) ON COMMIT DROP;

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    test_event.event_id,
    source_event.venue_id,
    source_event.manager_id,
    test_event.event_name,
    test_event.event_date
FROM (VALUES
    (-9101, 'Список дешевле порога', DATE '2091-02-01'),
    (-9102, 'Список ровно на пороге', DATE '2091-02-01'),
    (-9103, 'Превышение порога на копейку', DATE '2091-02-01'),
    (-9104, 'Список со скидкой и оплатой', DATE '2091-02-20'),
    (-9105, 'Повторяющиеся ID услуг', DATE '2091-02-01'),
    (-9106, 'Ранее заказанные услуги', DATE '2091-02-01'),
    (-9107, 'Актуальная цена прайс-листа', DATE '2091-02-01'),
    (-9108, 'Точное округление скидки', DATE '2091-02-01'),
    (-9109, 'Порог после скидки триггера', DATE '2091-02-01'),
    (-9110, 'Бесплатная услуга', DATE '2091-02-01'),
    (-9111, 'Ошибочные списки услуг', DATE '2091-02-01')
) AS test_event(event_id, event_name, event_date)
CROSS JOIN (SELECT venue_id, manager_id
            FROM event
            ORDER BY event_id
            LIMIT 1) AS source_event;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    e.event_id,
    e.event_id,
    selected_client.client_id,
    NULL,
    'основной',
    CURRENT_DATE,
    0
FROM event AS e
CROSS JOIN (SELECT client_id
            FROM client
            ORDER BY client_id
            LIMIT 1) AS selected_client
WHERE e.event_id BETWEEN -9111 AND -9101;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -9190,
    e.venue_id,
    c.client_id,
    c.contract_number,
    'дополнительный',
    CURRENT_DATE,
    0
FROM event AS e
JOIN contract AS c
  ON c.category_id = e.event_id AND c.contract_type = 'основной'
WHERE e.event_id = -9111;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -9199,
    -9199,
    client_id,
    NULL,
    'основной',
    CURRENT_DATE,
    0
FROM client
ORDER BY client_id
LIMIT 1;

INSERT INTO price_service(price_service_id, service_name, price)
VALUES
    (-9101, 'Услуга на 3000', 3000),
    (-9102, 'Услуга на 4000', 4000),
    (-9103, 'Услуга на 10000', 10000),
    (-9104, 'Услуга на 10000.01', 10000.01),
    (-9105, 'Услуга на 6000', 6000),
    (-9106, 'Услуга на 5000', 5000),
    (-9107, 'Услуга с изменяемой ценой', 2000),
    (-9108, 'Услуга на 0.05', 0.05),
    (-9109, 'Услуга на 5025', 5025),
    (-9110, 'Бесплатная услуга', 0);

INSERT INTO selected_service(selected_service_id, event_id, service_name, current_price, is_standard, quantity)
VALUES(-9106, -9106, 'Прежняя индивидуальная услуга', 10000, false, 1);

DO $$
DECLARE
    saved_count integer;
    saved_total numeric;
    saved_price numeric;
BEGIN
    -- 1. Список дешевле 10 000 добавляется без дополнительных 7%.
    CALL happy_time.add_event_services(ARRAY[-9101, -9102], -9101);
    SELECT 
        COUNT(*),
        SUM(total_price)
        INTO saved_count, saved_total
    FROM selected_service
    WHERE event_id = -9101;
    IF saved_count <> 2 OR saved_total IS DISTINCT FROM 7000 THEN
        RAISE EXCEPTION '1. ожидались две строки и сумма 7000, получено %, %', saved_count, saved_total;
    END IF;
    RAISE NOTICE '1. список дешевле порога: строк %, сумма из таблицы %', saved_count, saved_total;

    -- 2. При сумме ровно 10 000 скидка 7% не применяется.
    CALL happy_time.add_event_services(ARRAY[-9103], -9102);
    SELECT 
        total_price INTO saved_total
    FROM selected_service
    WHERE event_id = -9102;
    IF saved_total IS DISTINCT FROM 10000 THEN
        RAISE EXCEPTION '2. ожидалась сумма 10000 без скидки 7%%, получено %', saved_total;
    END IF;
    RAISE NOTICE '2. ровно на пороге, сумма из таблицы %', saved_total;

    -- 3. Превышение порога на копейку включает скидку 7%.
    CALL happy_time.add_event_services(ARRAY[-9104], -9103);
    SELECT 
        total_price INTO saved_total
    FROM selected_service
    WHERE event_id = -9103;
    IF saved_total IS DISTINCT FROM 9300.01 THEN
        RAISE EXCEPTION '3. ожидалась сумма 9300.01, получено %', saved_total;
    END IF;
    RAISE NOTICE '3. превышение порога на копейку, сумма после скидки %', saved_total;

    -- 4. Скидка 7% применяется ко всему новому списку услуг.
    CALL happy_time.add_event_services(ARRAY[-9105, -9106], -9104);
    SELECT 
        COUNT(*),
        SUM(total_price)
        INTO saved_count, saved_total
    FROM selected_service
    WHERE event_id = -9104;
    IF saved_count <> 2 OR saved_total IS DISTINCT FROM 10230 THEN
        RAISE EXCEPTION '4. ожидались две строки и сумма 10230, получено %, %', saved_count, saved_total;
    END IF;
    RAISE NOTICE '4. список со скидкой 7%%: строк %, сумма из таблицы %', saved_count, saved_total;

    -- 5. Повторяющиеся ID правильно учитывают скидки триггера и дополнительные 7%.
    CALL happy_time.add_event_services(ARRAY[-9105, -9105, -9105], -9105);
    SELECT 
        COUNT(*),
        SUM(total_price)
        INTO saved_count, saved_total
    FROM selected_service
    WHERE event_id = -9105;
    IF saved_count <> 3 OR saved_total IS DISTINCT FROM 16461 THEN
        RAISE EXCEPTION '5. ожидались три строки и сумма 16461, получено %, %', saved_count, saved_total;
    END IF;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE event_id = -9105 AND total_price NOT IN (5580, 5468.40, 5412.60)) THEN
        RAISE EXCEPTION '5. неверно совместились скидки триггера и процедуры';
    END IF;
    RAISE NOTICE '5. повторяющиеся ID учитывают скидки за единицы и дополнительные 7%%, сумма %', saved_total;

    -- 6. Прежние услуги не изменяются и не входят в сумму нового списка.
    CALL happy_time.add_event_services(ARRAY[-9101], -9106);
    SELECT 
        total_price INTO saved_price
    FROM selected_service
    WHERE selected_service_id = -9106;
    SELECT 
        total_price INTO saved_total
    FROM selected_service
    WHERE event_id = -9106 AND price_service_id = -9101;
    IF saved_price IS DISTINCT FROM 10000 OR saved_total IS DISTINCT FROM 3000 THEN
        RAISE EXCEPTION '6. ожидались прежняя сумма 10000 и новая 3000, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '6. прежняя сумма %, новая сумма %; порог проверяется только для новых услуг', saved_price, saved_total;

    -- 7. Используется актуальная цена прайс-листа; прежняя цена сохраняется.
    CALL happy_time.add_event_services(ARRAY[-9107], -9107);
    UPDATE price_service
    SET price = 2500
    WHERE price_service_id = -9107;
    CALL happy_time.add_event_services(ARRAY[-9107], -9107);
    SELECT 
        MIN(current_price),
        MAX(current_price),
        COUNT(*)
        INTO saved_price, saved_total, saved_count
    FROM selected_service
    WHERE event_id = -9107;
    IF saved_count <> 2 OR saved_price IS DISTINCT FROM 2000 OR saved_total IS DISTINCT FROM 2450 THEN
        RAISE EXCEPTION '7. ожидались прежняя цена 2000 и новая 2450, получено %, %', saved_price, saved_total;
    END IF;
    RAISE NOTICE '7. прежняя цена %, новая цена после обновления прайса и скидки триггера %', saved_price, saved_total;

    -- 8. Список NULL отклоняется.
    BEGIN
        CALL happy_time.add_event_services(NULL, -9111);
        RAISE EXCEPTION '8. список NULL не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Список услуг должен быть указан' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(8, SQLSTATE, SQLERRM);
        RAISE NOTICE '8. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 9. Пустой список отклоняется.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[]::integer[], -9111);
        RAISE EXCEPTION '9. пустой список не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Список услуг не должен быть пустым' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(9, SQLSTATE, SQLERRM);
        RAISE NOTICE '9. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 10. Элемент NULL вызывает откат всего списка.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101, NULL], -9111);
        RAISE EXCEPTION '10. элемент NULL не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Список услуг не должен содержать NULL' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(10, SQLSTATE, SQLERRM);
        RAISE NOTICE '10. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE event_id = -9111) THEN
        RAISE EXCEPTION '10. сохранилась часть ошибочного списка';
    END IF;

    -- 11. Несуществующая услуга вызывает откат всего списка.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101, -9199], -9111);
        RAISE EXCEPTION '11. отсутствующая услуга не отклонена';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Услуга % отсутствует в прайс-листе' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(11, SQLSTATE, SQLERRM);
        RAISE NOTICE '11. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;
    IF EXISTS (SELECT 1
                FROM selected_service
                WHERE event_id = -9111) THEN
        RAISE EXCEPTION '11. сохранилась часть ошибочного списка';
    END IF;

    -- 12. Несуществующий основной договор отклоняется.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101], -9198);
        RAISE EXCEPTION '12. несуществующий договор не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Основной договор % не найден' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(12, SQLSTATE, SQLERRM);
        RAISE NOTICE '12. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 13. Дополнительный договор вместо основного отклоняется.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101], -9190);
        RAISE EXCEPTION '13. дополнительный договор не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Основной договор % не найден' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(13, SQLSTATE, SQLERRM);
        RAISE NOTICE '13. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 14. ID договора NULL отклоняется.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101], NULL);
        RAISE EXCEPTION '14. ID договора NULL не отклонён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'ID основного договора должен быть указан' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(14, SQLSTATE, SQLERRM);
        RAISE NOTICE '14. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 15. Договор с несуществующим мероприятием отклоняется.
    BEGIN
        CALL happy_time.add_event_services(ARRAY[-9101], -9199);
        RAISE EXCEPTION '15. отсутствующее мероприятие не отклонено';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Мероприятие % не найдено' THEN
            RAISE;
        END IF;
        INSERT INTO pg_temp.procedure_03_errors
        VALUES(15, SQLSTATE, SQLERRM);
        RAISE NOTICE '15. ожидаемая ошибка [%]: %', SQLSTATE, SQLERRM;
    END;

    -- 16. Округление сохраняет точную сумму скидки 7% от всего списка.
    CALL happy_time.add_event_services(ARRAY[-9103, -9108, -9108], -9108);
    SELECT 
        COUNT(*),
        SUM(total_price)
        INTO saved_count, saved_total
    FROM selected_service
    WHERE event_id = -9108;
    IF saved_count <> 3 OR saved_total IS DISTINCT FROM 9300.09 THEN
        RAISE EXCEPTION '16. ожидались три строки и точная сумма 9300.09, получено %, %', saved_count, saved_total;
    END IF;
    RAISE NOTICE '16. скидка 7%% от суммы всего списка, фактический итог %', saved_total;

    -- 17. Порог 10 000 проверяется после расчёта скидок вторым триггером.
    CALL happy_time.add_event_services(ARRAY[-9109, -9109], -9109);
    SELECT 
        SUM(total_price) INTO saved_total
    FROM selected_service
    WHERE event_id = -9109;
    IF saved_total IS DISTINCT FROM 9949.50 THEN
        RAISE EXCEPTION '17. ожидалась сумма 9949.50 без дополнительных 7%%, получено %', saved_total;
    END IF;
    RAISE NOTICE '17. после скидок триггера сумма %; порог 10000 не превышен', saved_total;

    -- 18. Бесплатная услуга из прайс-листа добавляется.
    CALL happy_time.add_event_services(ARRAY[-9110], -9110);
    SELECT 
        COUNT(*),
        SUM(total_price)
        INTO saved_count, saved_total
    FROM selected_service
    WHERE event_id = -9110;
    IF saved_count <> 1 OR saved_total IS DISTINCT FROM 0 THEN
        RAISE EXCEPTION '18. ожидалась одна бесплатная услуга, получено строк %, сумма %', saved_count, saved_total;
    END IF;
    RAISE NOTICE '18. бесплатная услуга из прайс-листа добавлена, сумма %', saved_total;

    -- 19. Услуги после скидки правильно оплачиваются первой процедурой и проходят первый триггер.
    CALL happy_time.pay_events(DATE '2091-02-20', DATE '2091-02-20');
    SELECT 
        COUNT(*),
        SUM(amount)
        INTO saved_count, saved_total
    FROM payment_document
    WHERE contract_number = -9104 AND document_type = 'входящий';
    IF saved_count <> 1 OR saved_total IS DISTINCT FROM 10230 THEN
        RAISE EXCEPTION '19. ожидался один платёж на 10230, получено документов %, сумма %', saved_count, saved_total;
    END IF;
    RAISE NOTICE '19. первая процедура и первый триггер приняли оплату услуг после скидки: %', saved_total;
END;
$$;

SELECT 
    test_number AS "Тест",
    error_code AS "Код ошибки",
    error_message AS "Сообщение PostgreSQL"
FROM pg_temp.procedure_03_errors
ORDER BY test_number;

SELECT 
    document_number,
    contract_number,
    amount,
    document_type
FROM payment_document
WHERE contract_number = -9104;

SELECT 
    selected_service_id,
    event_id,
    price_service_id,
    service_name,
    quantity,
    current_price,
    total_price
FROM selected_service
WHERE event_id BETWEEN -9111 AND -9101
ORDER BY event_id DESC, selected_service_id;

ROLLBACK;
