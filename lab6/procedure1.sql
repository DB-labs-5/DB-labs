BEGIN;

--счетчик номеров
CREATE SEQUENCE IF NOT EXISTS happy_time.payment_document_number_seq AS integer;

ALTER TABLE happy_time.payment_document
ALTER COLUMN document_number SET DEFAULT nextval('happy_time.payment_document_number_seq');

ALTER SEQUENCE happy_time.payment_document_number_seq
OWNED BY happy_time.payment_document.document_number;

SELECT setval(
    'happy_time.payment_document_number_seq',
    GREATEST(COALESCE(MAX(document_number), 0), 
    (SELECT last_value FROM happy_time.payment_document_number_seq)),
    true
)
FROM happy_time.payment_document;




CREATE OR REPLACE PROCEDURE happy_time.pay_events(start_date date, end_date date)
LANGUAGE plpgsql
AS $$
DECLARE
    selected_event record;  --Одна запись с несколькими полями
    accountant integer;
    main_contract integer;
    contract_count integer;
    payment_amount numeric;
    payment_number integer;
    document_count integer := 0;
BEGIN
    IF start_date IS NULL OR end_date IS NULL THEN
        RAISE EXCEPTION 'Начальная и конечная даты должны быть указаны'
            USING ERRCODE = '23514';
    END IF;

    IF start_date > end_date THEN
        RAISE EXCEPTION 'Начальная дата не может быть позже конечной'
            USING ERRCODE = '23514';
    END IF;

    IF NOT EXISTS (SELECT 1
                    FROM happy_time.event
                    WHERE event_date BETWEEN start_date AND end_date) THEN
        RAISE NOTICE 'За период с % по % мероприятий нет', start_date, end_date;
        RETURN;
    END IF;


-- выбираем бухгалтера
    SELECT 
      MIN(employee_id)
    INTO accountant
    FROM happy_time.employee_position
    WHERE position_code = 2 AND hire_date <= CURRENT_DATE AND (dismissal_date IS NULL OR dismissal_date >= CURRENT_DATE);

    IF accountant IS NULL THEN
        RAISE EXCEPTION 'Нет действующего бухгалтера для оформления платежей'
            USING ERRCODE = '23514';
    END IF;



    FOR selected_event IN
        SELECT 
          event_id,
          event_name,
          event_date
        FROM happy_time.event
        WHERE event_date BETWEEN start_date AND end_date
        ORDER BY event_id
        FOR UPDATE
    LOOP
        SELECT 
          COUNT(*),
          MIN(contract_number)
        INTO contract_count, main_contract
        FROM happy_time.contract
        WHERE contract_type = 'основной' AND category_id = selected_event.event_id;

        IF contract_count <> 1 THEN
            RAISE EXCEPTION 'У мероприятия % должен быть один основной договор, найдено %', selected_event.event_id, contract_count
                USING ERRCODE = '23514';
        END IF;

        SELECT 
          COALESCE(SUM(COALESCE(total_price, current_price*quantity)), 0)
        INTO payment_amount
        FROM happy_time.selected_service
        WHERE event_id = selected_event.event_id;

        IF payment_amount <= 0 THEN
            RAISE EXCEPTION 'Стоимость услуг мероприятия % должна быть больше нуля', selected_event.event_id
                USING ERRCODE = '23514';
        END IF;

        INSERT INTO happy_time.payment_document(contract_number, accountant_id, payment_date, amount, document_type)
        VALUES(main_contract, accountant, CURRENT_DATE, payment_amount, 'входящий')
        RETURNING document_number INTO payment_number;

        document_count := document_count + 1;

        RAISE NOTICE 'Документ %, мероприятие % (%), дата мероприятия %, договор %, дата оплаты %, сумма %, бухгалтер %, тип входящий',
            payment_number, selected_event.event_id, selected_event.event_name,
            selected_event.event_date, main_contract, CURRENT_DATE, payment_amount, accountant;
    END LOOP;

    RAISE NOTICE 'Сформировано платежных документов: %', document_count;
END;
$$;

COMMIT;
