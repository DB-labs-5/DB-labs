BEGIN;

ALTER TABLE happy_time.selected_service
ADD COLUMN IF NOT EXISTS total_price numeric(24,2) CHECK (total_price >= 0);

UPDATE happy_time.selected_service
SET total_price = current_price*quantity
WHERE total_price IS NULL;

CREATE OR REPLACE FUNCTION happy_time.check_overpayment()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
    event_client record;
    service_total numeric;
    paid_total numeric;
BEGIN
    FOR event_client IN
        SELECT DISTINCT 
          main.category_id AS event_id, 
          main.client_id
        FROM inserted_payments AS n
        JOIN happy_time.contract AS c
          ON c.contract_number = n.contract_number
        JOIN happy_time.contract AS main
          ON main.contract_number = COALESCE(c.parent_contract_number, c.contract_number)
        WHERE main.contract_type = 'основной' 
        ORDER BY event_id, client_id
    LOOP
        PERFORM 1
        FROM happy_time.event
        WHERE event_id = event_client.event_id
        FOR UPDATE;

        SELECT 
          COALESCE(SUM(COALESCE(ss.total_price, ss.current_price*ss.quantity)), 0)
        INTO service_total
        FROM happy_time.selected_service AS ss
        WHERE ss.event_id = event_client.event_id;

        SELECT COALESCE(SUM(
                   CASE p.document_type
                       WHEN 'входящий' THEN p.amount
                       WHEN 'исходящий' THEN -p.amount
                   END), 0)
        INTO paid_total
        FROM happy_time.payment_document AS p
        JOIN happy_time.contract AS c
          ON c.contract_number = p.contract_number
        JOIN happy_time.contract AS main
          ON main.contract_number = COALESCE(c.parent_contract_number, c.contract_number)
        WHERE main.contract_type = 'основной' AND main.category_id = event_client.event_id AND main.client_id = event_client.client_id AND c.client_id = event_client.client_id;




        IF paid_total > service_total * 1.02 THEN
            RAISE EXCEPTION
                'Переплата: мероприятие %, клиент %, оплачено %, стоимость услуг %, лимит (102%%) %',
                event_client.event_id, event_client.client_id, paid_total,
                service_total, service_total * 1.02
                USING ERRCODE = '23514';
        END IF;
    END LOOP;

    RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_check_event_overpayment
    ON happy_time.payment_document;

DROP TRIGGER IF EXISTS trg_check_overpayment
    ON happy_time.payment_document;

CREATE TRIGGER trg_check_overpayment
AFTER INSERT ON happy_time.payment_document
REFERENCING NEW TABLE AS inserted_payments
FOR EACH STATEMENT
EXECUTE FUNCTION happy_time.check_overpayment();

COMMIT;
