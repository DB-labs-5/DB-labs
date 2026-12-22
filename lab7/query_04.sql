-- EXPLAIN (ANALYZE, BUFFERS)
WITH RECURSIVE
params AS (
   SELECT
    DATE(DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '1 month') AS month_start,
    DATE(DATE_TRUNC('month', CURRENT_DATE)) AS month_end
   

), days AS (
    SELECT month_start AS report_day 
    FROM params
    UNION ALL
    SELECT 
    DATE(d.report_day + INTERVAL '1 day')
    FROM days AS d
    CROSS JOIN params AS p
    WHERE d.report_day + INTERVAL '1 day' < p.month_end
),
service_totals AS (
    SELECT 
    event_id, 
    SUM(current_price * quantity) AS service_amount
    
    FROM happy_time.selected_service
    GROUP BY event_id
),
celebrity_totals AS (
    SELECT 
    event_id, 
    SUM(fee) AS celebrity_amount
    FROM happy_time.celebrity_participation
    GROUP BY event_id
),
month_events AS (
    SELECT
        main.contract_number AS main_number,
        main.signed_at,
        COALESCE(s.service_amount, 0) + COALESCE(v.rental_cost, 0) + COALESCE(c.celebrity_amount, 0) AS event_cost
    FROM happy_time.contract AS main
    JOIN happy_time.event AS e 
        ON e.event_id = main.category_id
    JOIN happy_time.venue AS v 
        ON v.venue_id = e.venue_id
    LEFT JOIN service_totals AS s 
        ON s.event_id = e.event_id
    LEFT JOIN celebrity_totals AS c 
        ON c.event_id = e.event_id
    CROSS JOIN params AS p
    WHERE main.contract_type = 'основной' AND main.signed_at >= p.month_start AND main.signed_at < p.month_end
),


  month_contracts AS (
    SELECT 
    ct.contract_number, 
    ct.signed_at
    FROM happy_time.contract AS ct
     JOIN month_events AS e
        ON e.main_number = CASE
            WHEN ct.contract_type = 'основной' THEN ct.contract_number
            ELSE ct.parent_contract_number
        END
), contracts_by_day AS (
    SELECT
        ct.signed_at AS report_day,
        COUNT(*) AS contract_count
    FROM month_contracts AS ct
    CROSS JOIN params AS p
    WHERE ct.signed_at >= p.month_start
      AND ct.signed_at < p.month_end
    GROUP BY ct.signed_at
), costs_by_day AS (
    SELECT
        signed_at AS report_day,
        SUM(event_cost) AS contract_amount
    FROM month_events
    GROUP BY signed_at
), payments_by_day AS (
    SELECT
        pd.payment_date AS report_day,
        COUNT(*) AS payment_count,
        SUM(pd.amount) AS payment_amount
    FROM happy_time.payment_document AS pd
     JOIN month_contracts AS ct
        ON ct.contract_number = pd.contract_number
    CROSS JOIN params AS p
    WHERE pd.document_type = 'входящий'
      AND pd.payment_date >= p.month_start
      AND pd.payment_date < p.month_end
    GROUP BY pd.payment_date
), daily_totals AS (
    SELECT
        d.report_day,
        COALESCE(c.contract_count, 0) AS contract_count,
        COALESCE(ec.contract_amount, 0) AS contract_amount,
        COALESCE(p.payment_count, 0) AS payment_count,
        COALESCE(p.payment_amount, 0) AS payment_amount
    FROM days AS d
    LEFT JOIN contracts_by_day AS c ON c.report_day = d.report_day
    LEFT JOIN costs_by_day AS ec ON ec.report_day = d.report_day
    LEFT JOIN payments_by_day AS p ON p.report_day = d.report_day
), daily_balances AS (
    SELECT
        report_day,
        COALESCE(SUM(contract_amount - payment_amount) OVER (ORDER BY report_day
            ROWS BETWEEN UNBOUNDED PRECEDING AND 1 PRECEDING), 0) AS opening_debt,
        contract_count,
        contract_amount,
        payment_count,
        payment_amount,
        SUM(contract_amount - payment_amount) OVER (
            ORDER BY report_day
            ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
        ) AS closing_debt
    FROM daily_totals
),

report_rows AS (
    SELECT
        EXTRACT(DAY FROM report_day) AS sort_key,
        CAST(EXTRACT(DAY FROM report_day) AS INTEGER) || ' ' ||
            CASE EXTRACT(MONTH FROM report_day)
                WHEN 1 THEN 'января' WHEN 2 THEN 'февраля'
             WHEN 3 THEN 'марта' WHEN 4 THEN 'апреля'
                WHEN 5 THEN 'мая' WHEN 6 THEN 'июня'
                WHEN 7 THEN 'июля' WHEN 8 THEN 'августа'
                WHEN 9 THEN 'сентября' WHEN 10 THEN 'октября'
                WHEN 11 THEN 'ноября' WHEN 12 THEN 'декабря'
            END AS day_label,
        opening_debt, contract_count, contract_amount,
        payment_count, payment_amount, closing_debt
    FROM daily_balances
    UNION ALL
    SELECT
        32, 'Итого', 0,
        SUM(contract_count), SUM(contract_amount),
        SUM(payment_count), SUM(payment_amount),
        SUM(contract_amount - payment_amount)
    FROM daily_totals
)
SELECT
    day_label AS "День месяца",
    opening_debt AS "Долг на начало дня",
    contract_count AS "Количество договоров",
    contract_amount AS "Сумма договоров",
    payment_count AS "Входящих платежей",
    payment_amount AS "Сумма входящих платежей",
    closing_debt AS "Долг на конец дня"
FROM report_rows
ORDER BY sort_key;
