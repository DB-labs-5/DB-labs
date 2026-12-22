BEGIN;

CREATE OR REPLACE PROCEDURE happy_time.add_event_services(service_ids integer[], main_contract_id integer)
LANGUAGE plpgsql
AS $$
DECLARE
    event_number integer;
    service_number integer;
    selected_number integer;
    selected_name text;
    added_services integer[] := ARRAY[]::integer[];
    service_count integer := 0;
    services_total numeric := 0;
    row_total numeric;
    subtotal numeric := 0;
    charged_total numeric := 0;
    next_total numeric;
    service_info record;
BEGIN
    IF service_ids IS NULL THEN
        RAISE EXCEPTION 'Список услуг должен быть указан'
            USING ERRCODE = '23514';
    END IF;

    IF main_contract_id IS NULL THEN
        RAISE EXCEPTION 'ID основного договора должен быть указан'
            USING ERRCODE = '23514';
    END IF;

    SELECT 
      category_id
    INTO event_number
    FROM happy_time.contract
    WHERE contract_number = main_contract_id AND contract_type = 'основной';

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Основной договор % не найден', main_contract_id
            USING ERRCODE = '23514';
    END IF;

    PERFORM 1
    FROM happy_time.event
    WHERE event_id = event_number
    FOR UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Мероприятие % не найдено', event_number
            USING ERRCODE = '23514';
    END IF;

    FOREACH service_number IN ARRAY service_ids LOOP
        IF service_number IS NULL THEN
            RAISE EXCEPTION 'Список услуг не должен содержать NULL'
                USING ERRCODE = '23514';
        END IF;

        SELECT 
          service_name
        INTO selected_name
        FROM happy_time.price_service
        WHERE price_service_id = service_number;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Услуга % отсутствует в прайс-листе', service_number
                USING ERRCODE = '23514';
        END IF;

        INSERT INTO happy_time.selected_service(event_id, price_service_id, service_name, is_standard, quantity)
        VALUES(event_number, service_number, selected_name, true, 1)
        RETURNING selected_service_id, total_price INTO selected_number, row_total;

        service_count := service_count + 1;
        added_services[service_count] := selected_number;
        services_total := services_total + row_total;
    END LOOP;

    IF service_count = 0 THEN
        RAISE EXCEPTION 'Список услуг не должен быть пустым'
            USING ERRCODE = '23514';
    END IF;

    IF services_total > 10000 THEN
        FOREACH selected_number IN ARRAY added_services LOOP
            SELECT 
              total_price
            INTO row_total
            FROM happy_time.selected_service
            WHERE selected_service_id = selected_number;

            subtotal := subtotal + row_total;
            next_total := ROUND(subtotal*0.93, 2);

            UPDATE happy_time.selected_service
            SET total_price = next_total-charged_total,
                current_price = (next_total-charged_total)/quantity
            WHERE selected_service_id = selected_number;

            charged_total := next_total;
        END LOOP;

        RAISE NOTICE 'Дополнительная скидка 7%% применена к новым услугам';
    ELSE
        charged_total := services_total;
    END IF;

    FOREACH selected_number IN ARRAY added_services LOOP
        SELECT 
          selected_service_id,
          service_name,
          quantity,
          current_price,
          total_price
        INTO service_info
        FROM happy_time.selected_service
        WHERE selected_service_id = selected_number;

        RAISE NOTICE 'Заказанная услуга %, название %, мероприятие %, количество %, цена %, сумма %',
            service_info.selected_service_id, service_info.service_name, event_number,
            service_info.quantity, service_info.current_price, service_info.total_price;
    END LOOP;

    RAISE NOTICE 'Добавлено услуг: %, сумма до дополнительной скидки: %, итоговая сумма: %',
        service_count, services_total, charged_total;
END;
$$;

COMMIT;
