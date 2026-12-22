
BEGIN;
SET LOCAL search_path TO happy_time, public;

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    -6001, 
    venue_id, 
    manager_id, 
    'тест переплаты', 
    DATE '2026-12-01'
FROM event 
ORDER BY event_id 
LIMIT 1;

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    -6002, 
    venue_id, 
    manager_id, 
    'другое мероприятие', 
    DATE '2026-12-02'
FROM event 
ORDER BY event_id DESC 
LIMIT 1;

INSERT INTO selected_service(selected_service_id, event_id, service_name, current_price, is_standard, quantity)
VALUES
    (-6001, -6001, 'Тестовая услуга А', 3000, false, 2),
    (-6002, -6001, 'Тестовая услуга Б', 4000, false, 1);
--3000 * 2 + 4000 * 1 = 10000  лимит = 10200.

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -6001, 
    -6001, 
    client_id, 
    NULL, 
    'основной', 
    CURRENT_DATE, 
    0
FROM client 
ORDER BY client_id 
LIMIT 1;


INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -6002, 
    venue_id, 
    c.client_id, 
    -6001, 
    'дополнительный', 
    CURRENT_DATE, 
    0
FROM event e 
CROSS JOIN contract c
WHERE e.event_id = -6001 AND c.contract_number = -6001;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    -6003, 
    -6002, 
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
    accountant integer;
    count integer;
BEGIN
    SELECT 
        employee_id 
        INTO STRICT accountant
    FROM employee 
    ORDER BY employee_id 
    LIMIT 1;

    -- 1.платёж по основному договору
    INSERT INTO payment_document 
    VALUES(-6101, -6001, accountant, CURRENT_DATE, 6000, 'входящий');
    RAISE NOTICE '1. платёж 6000 принят';

    -- 2.дополнительно 10200.
    INSERT INTO payment_document 
    VALUES(-6102, -6002, accountant, CURRENT_DATE, 4200, 'входящий');
    RAISE NOTICE '2. ровно 102%% (10200) разрешены';

    -- 3.превышение на одну копейку.
    BEGIN
        INSERT INTO payment_document 
        VALUES(-6103, -6002, accountant, CURRENT_DATE, 0.01, 'входящий');
        RAISE EXCEPTION '3. пропущена переплата';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN 
            RAISE;
        END IF;
        RAISE NOTICE '3. отклонено 10200.01; %', SQLERRM;
    END;
    IF EXISTS (SELECT 1 
                FROM payment_document 
                WHERE document_number = -6103) THEN
        RAISE EXCEPTION '3. ошибочный документ сохранился';
    END IF;

    -- 4.возврат 
    INSERT INTO payment_document
    VALUES(-6104, -6001, accountant, CURRENT_DATE, 200, 'исходящий');
    RAISE NOTICE '4. возврат уменьшил оплату';

    -- 5.два платежа по 150
    BEGIN
        INSERT INTO payment_document 
        VALUES
            (-6105, -6001, accountant, CURRENT_DATE, 150, 'входящий'),
            (-6106, -6002, accountant, CURRENT_DATE, 150, 'входящий');
        RAISE EXCEPTION '5. пропущена пакетная переплата';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN 
            RAISE; 
        END IF;
        RAISE NOTICE '5. весь INSERT из двух строк отклонён';
    END;
    SELECT 
        COUNT(*) INTO count 
    FROM payment_document
    WHERE document_number IN (-6105, -6106);
    IF count <> 0 THEN 
        RAISE EXCEPTION '5.частичная вставка'; 
    END IF;

    -- 6. два платежа по 100
    INSERT INTO payment_document 
    VALUES
        (-6107, -6001, accountant, CURRENT_DATE, 100, 'входящий'),
        (-6108, -6002, accountant, CURRENT_DATE, 100, 'входящий');
    SELECT 
        COUNT(*) INTO count 
    FROM payment_document
    WHERE document_number IN (-6107, -6108);
    IF count <> 2 THEN 
        RAISE EXCEPTION '6. сохранены не обе строки'; 
    END IF;
    RAISE NOTICE '6. два платежа приняты';

    -- 7. Мероприятие без услуг
    BEGIN
        INSERT INTO payment_document 
        VALUES (-6109, -6003, accountant, CURRENT_DATE, 0.01, 'входящий');
        RAISE EXCEPTION '7. платёж без услуг разрешён';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN 
            RAISE; 
        END IF;
        RAISE NOTICE '7. платёж за мероприятие без услуг отклонён';
    END;

    -- 8. Пустая вставка не должна вызывать ошибку.
    INSERT INTO payment_document
    SELECT * 
    FROM payment_document 
    WHERE false;
    RAISE NOTICE '8. пустой INSERT обработан';

    -- 9. Нет округления лимита вверх: 0.33 * 1.02 = 0.3366.
    INSERT INTO selected_service(selected_service_id, event_id, service_name, current_price, is_standard, quantity)
    VALUES (-6003, -6002, 'Услуга с дробной ценой', 0.33, false, 1);
    BEGIN
        INSERT INTO payment_document 
        VALUES(-6110, -6003, accountant, CURRENT_DATE, 0.34, 'входящий');
        RAISE EXCEPTION '9. лимит ошибочно округлён вверх';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN 
            RAISE; 
        END IF;
        RAISE NOTICE '9. 0.34 > 0.3366, платёж отклонён';
    END;

    -- 10. Несколько мероприятий: допустимая строка тоже откатывается, если другая строка того же INSERT нарушает правило.
    BEGIN
        INSERT INTO payment_document 
        VALUES
            (-6111, -6003, accountant, CURRENT_DATE, 0.33, 'входящий'),
            (-6112, -6001, accountant, CURRENT_DATE, 0.01, 'входящий');
        RAISE EXCEPTION '10/смешанная вставка разрешена';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN RAISE; END IF;
        RAISE NOTICE '10. пакет разных мероприятий целиком отклонён';
    END;
    IF EXISTS (SELECT 1 
                FROM payment_document
               WHERE document_number IN (-6111, -6112)) THEN
        RAISE EXCEPTION '10. частичная вставка';
    END IF;

    -- 11. Тот же клиент, другое мероприятие: платежи не смешиваются.
    INSERT INTO payment_document VALUES
        (-6113, -6003, accountant, CURRENT_DATE, 0.33, 'входящий');
    RAISE NOTICE '11. другое мероприятие оплачено независимо';
END;
$$;


SELECT 
    document_number, 
    contract_number, 
    amount, 
    document_type
FROM payment_document
WHERE document_number BETWEEN -6199 AND -6100
ORDER BY document_number DESC;

ROLLBACK;
