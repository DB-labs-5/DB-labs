BEGIN;

ALTER TABLE happy_time.selected_service
ADD COLUMN IF NOT EXISTS total_price numeric(24,2) CHECK (total_price >= 0);

UPDATE happy_time.selected_service
SET total_price = current_price*quantity
WHERE total_price IS NULL;

CREATE OR REPLACE FUNCTION happy_time.set_service_price()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    actual_price numeric;
    service_quantity bigint;
    unit_number integer := 1;
    unit_price numeric(14,2);
    discount integer;
BEGIN
    IF NEW.quantity IS NULL OR NEW.quantity <= 0 THEN
        RAISE EXCEPTION 'Количество услуги должно быть больше нуля'
            USING ERRCODE = '23514';
    END IF;

    IF NEW.price_service_id IS NULL THEN
        NEW.total_price := NEW.current_price*NEW.quantity;
        RETURN NEW;
    END IF;

    PERFORM 1
    FROM happy_time.event
    WHERE event_id = NEW.event_id
    FOR UPDATE;

    SELECT 
      price
    INTO actual_price
    FROM happy_time.price_service
    WHERE price_service_id = NEW.price_service_id;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Услуга % отсутствует в прайс-листе', NEW.price_service_id
            USING ERRCODE = '23514';
    END IF;

    SELECT 
      COALESCE(SUM(quantity), 0)
    INTO service_quantity
    FROM happy_time.selected_service
    WHERE event_id = NEW.event_id AND price_service_id = NEW.price_service_id;

    NEW.total_price := 0;

    WHILE unit_number <= NEW.quantity AND service_quantity + unit_number < 10 LOOP
        IF service_quantity + unit_number = 1 THEN
            discount := 0;
        ELSE
            discount := service_quantity + unit_number;
        END IF;

        unit_price := ROUND(actual_price*(1-discount/100.0), 2);
        NEW.total_price := NEW.total_price + unit_price;
        unit_number := unit_number + 1;
    END LOOP;

    IF unit_number <= NEW.quantity THEN
        unit_price := ROUND(actual_price*0.9, 2);
        NEW.total_price := NEW.total_price + (NEW.quantity-unit_number+1)*unit_price;
    END IF;

    NEW.current_price := NEW.total_price/NEW.quantity;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_set_service_price
    ON happy_time.selected_service;

CREATE TRIGGER trg_set_service_price
BEFORE INSERT ON happy_time.selected_service
FOR EACH ROW
EXECUTE FUNCTION happy_time.set_service_price();

COMMIT;
