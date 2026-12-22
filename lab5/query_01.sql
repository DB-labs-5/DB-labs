
WITH celebrity_totals AS (
    SELECT
        event_id,
        COUNT(*) AS celebrity_count,
        SUM(fee) AS celebrity_amount
    FROM happy_time.celebrity_participation
    GROUP BY event_id
),

event_payments AS (
    SELECT
        main.category_id AS event_id,
        SUM(CASE
                WHEN p.document_type = 'входящий' THEN p.amount
                WHEN p.document_type = 'исходящий' THEN -p.amount
                ELSE 0
            END) AS amount_paid
    FROM happy_time.contract AS main
    JOIN happy_time.contract AS paid_contract
        ON paid_contract.contract_number = main.contract_number
        OR paid_contract.parent_contract_number = main.contract_number
    LEFT JOIN happy_time.payment_document AS p
        ON p.contract_number = paid_contract.contract_number
    WHERE main.contract_type = 'основной'
    GROUP BY main.category_id
), event_costs AS (
    SELECT
        e.event_id,
        e.event_name,
        e.event_date,
        COALESCE(c.full_name, c.organization_name) AS client_name,
        COALESCE(stars.celebrity_count, 0) AS celebrity_count,
        COALESCE(stars.celebrity_amount, 0) AS celebrity_amount,
        COUNT(DISTINCT ss.service_name) AS different_services,
        COALESCE(SUM(ss.quantity), 0) AS service_quantity,
        COALESCE(SUM(ss.current_price * ss.quantity), 0) AS service_amount,
        COALESCE(v.rental_cost, 0) AS rental_amount,
        COALESCE(SUM(ss.current_price * ss.quantity), 0) + COALESCE(v.rental_cost, 0) + COALESCE(stars.celebrity_amount, 0) AS total_cost, COALESCE(payments.amount_paid, 0) AS amount_paid
    FROM happy_time.event AS e
    JOIN happy_time.venue AS v
        ON v.venue_id = e.venue_id
    JOIN happy_time.contract AS ct
        ON ct.category_id = e.event_id
    JOIN happy_time.client AS c
        ON c.client_id = ct.client_id
    LEFT JOIN happy_time.selected_service AS ss
        ON ss.event_id = e.event_id
    LEFT JOIN celebrity_totals AS stars
        ON stars.event_id = e.event_id
    LEFT JOIN event_payments AS payments
        ON payments.event_id = e.event_id
    WHERE ct.contract_type = 'основной'
    GROUP BY
        e.event_id,
        e.event_name,
        e.event_date,
        c.client_id,
        c.full_name,
        c.organization_name,
        stars.celebrity_count,
        stars.celebrity_amount,
        v.rental_cost,
        payments.amount_paid
    HAVING COALESCE(SUM(ss.current_price * ss.quantity), 0)  + COALESCE(v.rental_cost, 0) + COALESCE(stars.celebrity_amount, 0) > 0
)
SELECT
    event_name AS "Название события",
    event_date AS "Дата проведения",
    client_name AS "Заказчик",
    service_amount AS "Базовая цена ивента",
    celebrity_count AS "Количество знаменитостей",
    celebrity_amount AS "Сумма по знаменитостям",
    different_services AS "Количество разных услуг",
    service_quantity AS "Общее число услуг",
    service_amount AS "Сумма по услугам",
    rental_amount AS "Сумма аренды",
    total_cost AS "Общая стоимость ивента",
    amount_paid AS "Оплачено по ивенту",
    CASE
        WHEN total_cost > amount_paid THEN total_cost - amount_paid
        ELSE 0
    END AS "Осталось заплатить"
FROM event_costs
ORDER BY total_cost DESC, event_id;
