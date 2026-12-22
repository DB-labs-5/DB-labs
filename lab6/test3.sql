BEGIN;
SET LOCAL search_path TO happy_time, public;

INSERT INTO venue(venue_id, venue_type, address, venue_name, area, rental_cost)
VALUES(-8101, 'Тестовое помещение', 'Тестовый адрес', 'Тест процедуры оплаты', 100, 70000);

INSERT INTO event(event_id, venue_id, manager_id, event_name, event_date)
SELECT 
    test_event.event_id,
    -8101,
    manager.manager_id,
    test_event.event_name,
    test_event.event_date
FROM (VALUES
    (-8101, 'Начальная граница периода', DATE '2090-01-01'),
    (-8102, 'Конечная граница периода', DATE '2090-01-31'),
    (-8103, 'До начала периода', DATE '2089-12-31'),
    (-8104, 'После конца периода', DATE '2090-02-01'),
    (-8105, 'Мероприятие без услуг', DATE '2090-03-10'),
    (-8106, 'Мероприятие без договора', DATE '2090-04-10'),
    (-8107, 'Мероприятие с частичной оплатой', DATE '2090-05-10'),
    (-8110, 'Первый документ общего вызова', DATE '2090-06-01'),
    (-8109, 'Второй документ с переплатой', DATE '2090-06-02'),
    (-8111, 'Мероприятие с двумя основными договорами', DATE '2090-07-10')
) AS test_event(event_id, event_name, event_date)
CROSS JOIN (SELECT manager_id
            FROM event
            ORDER BY event_id
            LIMIT 1) AS manager;

INSERT INTO contract(contract_number, category_id, client_id, parent_contract_number, contract_type, signed_at, penalty)
SELECT 
    test_contract.contract_number,
    test_contract.category_id,
    selected_client.client_id,
    test_contract.parent_contract_number,
    test_contract.contract_type,
    CURRENT_DATE,
    0
FROM (VALUES
    (-8101, -8101, NULL, 'основной'),
    (-8102, -8102, NULL, 'основной'),
    (-8103, -8101, -8101, 'дополнительный'),
    (-8104, -8103, NULL, 'основной'),
    (-8105, -8104, NULL, 'основной'),
    (-8106, -8105, NULL, 'основной'),
    (-8107, -8107, NULL, 'основной'),
    (-8110, -8110, NULL, 'основной'),
    (-8109, -8109, NULL, 'основной'),
    (-8111, -8111, NULL, 'основной'),
    (-8112, -8111, NULL, 'основной')
) AS test_contract(contract_number, category_id, parent_contract_number, contract_type)
CROSS JOIN (SELECT client_id
            FROM client
            ORDER BY client_id
            LIMIT 1) AS selected_client;

INSERT INTO price_service(price_service_id, service_name, price)
VALUES(-8101, 'Тестовая услуга процедуры оплаты', 10000);

INSERT INTO selected_service(selected_service_id, event_id, price_service_id, service_name, is_standard, quantity)
VALUES
    (-8101, -8101, -8101, 'Тестовая услуга процедуры оплаты', true, 3),
    (-8102, -8102, -8101, 'Тестовая услуга процедуры оплаты', true, 2);

INSERT INTO selected_service(selected_service_id, event_id, service_name, current_price, is_standard, quantity)
VALUES
    (-8103, -8103, 'Услуга до начала периода', 1000, false, 1),
    (-8104, -8104, 'Услуга после конца периода', 2000, false, 1),
    (-8106, -8106, 'Услуга без договора', 7000, false, 1),
    (-8107, -8107, 'Услуга с частичной оплатой', 10000, false, 1),
    (-8110, -8110, 'Услуга первого документа', 3000, false, 1),
    (-8109, -8109, 'Услуга второго документа', 4000, false, 1),
    (-8111, -8111, 'Услуга с двумя договорами', 1000, false, 1);

INSERT INTO celebrity_participation(event_id, celebrity_id, fee)
SELECT 
    -8101,
    celebrity_id,
    50000
FROM celebrity
ORDER BY celebrity_id
LIMIT 1;

INSERT INTO payment_document(document_number, contract_number, accountant_id, payment_date, amount, document_type)
SELECT 
    test_payment.document_number,
    test_payment.contract_number,
    selected_accountant.employee_id,
    CURRENT_DATE,
    1000,
    'входящий'
FROM (VALUES
    (-8401, -8107),
    (-8402, -8109)
) AS test_payment(document_number, contract_number)
CROSS JOIN (SELECT MIN(employee_id) AS employee_id
            FROM employee_position
            WHERE position_code = 2 AND hire_date <= CURRENT_DATE AND (dismissal_date IS NULL OR dismissal_date >= CURRENT_DATE)) AS selected_accountant;

DO $$
DECLARE
    saved_count integer;
    previous_count integer;
    expected_accountant integer;
BEGIN

    -- 1. Обе границы периода включаются; мероприятия вне периода не оплачиваются.
    CALL happy_time.pay_events(DATE '2090-01-01', DATE '2090-01-31');
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document
    WHERE contract_number IN (-8101, -8102);
    IF saved_count <> 2 THEN
        RAISE EXCEPTION '1. ожидались два документа, получено %', saved_count;
    END IF;
    IF EXISTS (SELECT 1
                FROM payment_document
                WHERE contract_number IN (-8104, -8105)) THEN
        RAISE EXCEPTION '1. оплачено мероприятие за пределами периода';
    END IF;
    RAISE NOTICE '1. обе границы периода включены; мероприятия до и после периода не оплачены';

    -- 2. Суммы платежей равны точной стоимости услуг, без аренды и гонораров.
    IF EXISTS (SELECT 1
                FROM payment_document
                WHERE (contract_number = -8101 AND amount <> 29500)
                   OR (contract_number = -8102 AND amount <> 19800)) THEN
        RAISE EXCEPTION '2. неверная сумма платежного документа';
    END IF;
    RAISE NOTICE '2. точные суммы услуг 29500 и 19800; аренда и гонорар не включены';

    -- 3. Правильно заполнены номер, тип, дата, бухгалтер и основной договор документа.
    SELECT 
        MIN(employee_id) INTO expected_accountant
    FROM employee_position
    WHERE position_code = 2 AND hire_date <= CURRENT_DATE AND (dismissal_date IS NULL OR dismissal_date >= CURRENT_DATE);
    IF EXISTS (SELECT 1
                FROM payment_document
                WHERE contract_number IN (-8101, -8102)
                  AND (document_type <> 'входящий' OR payment_date <> CURRENT_DATE OR accountant_id <> expected_accountant)) THEN
        RAISE EXCEPTION '3. неверно заполнены поля документа';
    END IF;
    IF EXISTS (SELECT 1
                FROM payment_document
                WHERE contract_number = -8103) THEN
        RAISE EXCEPTION '3. создан лишний документ по дополнительному договору';
    END IF;
    RAISE NOTICE '3. заполнены тип, дата, бухгалтер и уникальный номер; документы относятся к основным договорам';

    -- 4. Период без мероприятий обрабатывается без создания документов.
    SELECT 
        COUNT(*) INTO previous_count
    FROM payment_document;
    CALL happy_time.pay_events(DATE '2092-01-01', DATE '2092-01-31');
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document;
    IF saved_count <> previous_count THEN
        RAISE EXCEPTION '4. созданы документы для пустого периода';
    END IF;
    RAISE NOTICE '4. пустой период обработан без создания документов';

    -- 5. Начальная дата NULL отклоняется.
    BEGIN
        CALL happy_time.pay_events(NULL, DATE '2090-01-31');
        RAISE EXCEPTION '5. разрешена пустая начальная дата';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Начальная и конечная даты должны быть указаны' THEN
            RAISE;
        END IF;
        RAISE NOTICE '5. пустая начальная дата отклонена';
    END;

    -- 6. Конечная дата NULL отклоняется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-01-01', NULL);
        RAISE EXCEPTION '6. разрешена пустая конечная дата';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Начальная и конечная даты должны быть указаны' THEN
            RAISE;
        END IF;
        RAISE NOTICE '6. пустая конечная дата отклонена';
    END;

    -- 7. Начальная дата позже конечной отклоняется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-01-31', DATE '2090-01-01');
        RAISE EXCEPTION '7. разрешён обратный период';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Начальная дата не может быть позже конечной' THEN
            RAISE;
        END IF;
        RAISE NOTICE '7. начальная дата позже конечной отклонена';
    END;

    -- 8. Период из одного дня обрабатывается.
    CALL happy_time.pay_events(DATE '2090-02-01', DATE '2090-02-01');
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document
    WHERE contract_number = -8105 AND amount = 2000;
    IF saved_count <> 1 THEN
        RAISE EXCEPTION '8. неверно обработан период из одного дня';
    END IF;
    RAISE NOTICE '8. период из одного дня разрешён, создан документ на 2000';

    -- 9. Мероприятие без услуг отклоняется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-03-10', DATE '2090-03-10');
        RAISE EXCEPTION '9. разрешён документ с нулевой суммой';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Стоимость услуг мероприятия % должна быть больше нуля' THEN
            RAISE;
        END IF;
        RAISE NOTICE '9. мероприятие без услуг отклонено';
    END;

    -- 10. Мероприятие без основного договора отклоняется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-04-10', DATE '2090-04-10');
        RAISE EXCEPTION '10. разрешена оплата без основного договора';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'У мероприятия % должен быть один основной договор, найдено 0' THEN
            RAISE;
        END IF;
        RAISE NOTICE '10. мероприятие без основного договора отклонено';
    END;

    -- 11. Мероприятие с несколькими основными договорами отклоняется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-07-10', DATE '2090-07-10');
        RAISE EXCEPTION '11. разрешены два основных договора';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'У мероприятия % должен быть один основной договор, найдено 2' THEN
            RAISE;
        END IF;
        RAISE NOTICE '11. неоднозначный выбор основного договора отклонён';
    END;

    -- 12. При прежней частичной оплате первый триггер блокирует возникающую переплату.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-05-10', DATE '2090-05-10');
        RAISE EXCEPTION '12. пропущена переплата при частичной оплате';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN
            RAISE;
        END IF;
        RAISE NOTICE '12. процедура формирует полную сумму; первый триггер отклонил переплату';
    END;
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document
    WHERE contract_number = -8107;
    IF saved_count <> 1 THEN
        RAISE EXCEPTION '12. изменилось количество прежних платежей';
    END IF;

    -- 13. Повторная полная оплата уже оплаченных мероприятий блокируется.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-01-01', DATE '2090-01-31');
        RAISE EXCEPTION '13. повторная полная оплата разрешена';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN
            RAISE;
        END IF;
        RAISE NOTICE '13. повторный вызов для оплаченных мероприятий отклонён';
    END;
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document
    WHERE contract_number IN (-8101, -8102);
    IF saved_count <> 2 THEN
        RAISE EXCEPTION '13. появились повторные платежи';
    END IF;

    -- 14. Отсутствие действующего бухгалтера вызывает ошибку.
    BEGIN
        UPDATE employee_position
        SET position_code = 3
        WHERE position_code = 2;
        CALL happy_time.pay_events(DATE '2089-12-31', DATE '2089-12-31');
        RAISE EXCEPTION '14. разрешена оплата без бухгалтера';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM <> 'Нет действующего бухгалтера для оформления платежей' THEN
            RAISE;
        END IF;
        RAISE NOTICE '14. отсутствие действующего бухгалтера отклонено';
    END;
    IF NOT EXISTS (SELECT 1
                    FROM employee_position
                    WHERE position_code = 2 AND employee_id = expected_accountant) THEN
        RAISE EXCEPTION '14. тестовые изменения должностей не откатились';
    END IF;

    -- 15. Ошибка второго мероприятия откатывает весь вызов, включая первый созданный документ.
    BEGIN
        CALL happy_time.pay_events(DATE '2090-06-01', DATE '2090-06-02');
        RAISE EXCEPTION '15. пропущена ошибка второго документа';
    EXCEPTION WHEN check_violation THEN
        IF SQLERRM NOT LIKE 'Переплата:%' THEN
            RAISE;
        END IF;
    END;
    IF EXISTS (SELECT 1
                FROM payment_document
                WHERE contract_number = -8110) THEN
        RAISE EXCEPTION '15. первый документ не откатился';
    END IF;
    SELECT 
        COUNT(*) INTO saved_count
    FROM payment_document
    WHERE contract_number = -8109;
    IF saved_count <> 1 THEN
        RAISE EXCEPTION '15. не сохранён исходный платёж второго мероприятия';
    END IF;
    RAISE NOTICE '15. ошибка второго мероприятия откатила весь вызов, включая первый документ';
END;
$$;

SELECT 
    p.document_number,
    p.contract_number,
    c.category_id AS event_id,
    p.payment_date,
    p.amount,
    p.accountant_id,
    p.document_type
FROM payment_document AS p
JOIN contract AS c
  ON c.contract_number = p.contract_number
WHERE c.contract_number IN (-8101, -8102, -8105)
ORDER BY p.document_number;

ROLLBACK;
