
WITH report_period AS (
    SELECT
        DATE(DATE_TRUNC('month', CURRENT_DATE) - INTERVAL '1 month') AS month_start,
       DATE(DATE_TRUNC('month', CURRENT_DATE)) AS next_month_start
),

-- WITH report_period AS (
--    SELECT
--        DATE '2026-03-01' AS month_start,
--        DATE '2026-04-01' AS next_month_start
-- ),
employee_roles AS (
    SELECT DISTINCT
        ep.employee_id,
        ep.position_code
    FROM happy_time.employee_position AS ep
    CROSS JOIN report_period AS rp
    WHERE ep.hire_date < rp.next_month_start
      AND (ep.dismissal_date IS NULL OR ep.dismissal_date >= rp.month_start)
), service_costs AS (
    SELECT
        ss.event_id,
        SUM(ss.current_price * ss.quantity) AS service_amount
    FROM happy_time.selected_service AS ss
    GROUP BY ss.event_id
), celebrity_costs AS (
    SELECT
        cp.event_id,
        SUM(cp.fee) AS celebrity_amount
    FROM happy_time.celebrity_participation AS cp
    GROUP BY cp.event_id
), event_costs AS (
    SELECT
        e.event_id,
        e.manager_id,
        COALESCE(sc.service_amount, 0) + COALESCE(v.rental_cost, 0) + COALESCE(cc.celebrity_amount, 0) AS total_cost
    FROM happy_time.event AS e
    LEFT JOIN service_costs AS sc
        ON sc.event_id = e.event_id
    LEFT JOIN celebrity_costs AS cc
        ON cc.event_id = e.event_id
    LEFT JOIN happy_time.venue AS v
        ON v.venue_id = e.venue_id
), manager_contracts AS (
    SELECT
        ec.event_id,
        ec.manager_id,
        ec.total_cost,
        ct.client_id
    FROM happy_time.contract AS ct
      JOIN event_costs AS ec
        ON ec.event_id = ct.category_id
    CROSS JOIN report_period AS rp
    WHERE ct.contract_type = 'основной'
      AND ct.signed_at >= rp.month_start
      AND ct.signed_at < rp.next_month_start
      AND EXISTS (
          SELECT 1
          FROM happy_time.employee_position AS ep
          WHERE ep.employee_id = ec.manager_id AND ep.position_code = 1 AND ep.hire_date <= ct.signed_at AND (ep.dismissal_date IS NULL OR ep.dismissal_date >= ct.signed_at)
      )
),
manager_events AS (
    SELECT DISTINCT
        event_id,
        manager_id,
        total_cost
    FROM manager_contracts
),
manager_event_stats AS (
    SELECT
        manager_id,
        COUNT(*) AS event_count,
        SUM(total_cost) AS events_amount
    FROM manager_events
    GROUP BY manager_id
),
manager_client_stats AS (
    SELECT
        manager_id,
        COUNT(DISTINCT client_id) AS client_count
    FROM manager_contracts
    GROUP BY manager_id
),
accountant_stats AS (
    SELECT
        p.accountant_id,
        COUNT(*) AS payment_count,
        SUM(p.amount) AS payments_amount,
        AVG(p.amount) AS average_payment
    FROM happy_time.payment_document AS p
    CROSS JOIN report_period AS rp
    WHERE p.payment_date >= rp.month_start
      AND p.payment_date < rp.next_month_start
      AND EXISTS (
          SELECT 1
          FROM happy_time.employee_position AS ep
          WHERE ep.employee_id = p.accountant_id AND ep.position_code = 2 AND ep.hire_date <= p.payment_date AND (ep.dismissal_date IS NULL OR ep.dismissal_date >= p.payment_date)
      )
    GROUP BY p.accountant_id
)
SELECT
    e.full_name AS "ФИО сотрудника",
    jp.position_name AS "Должность",
    CASE
        WHEN er.position_code = 1 THEN COALESCE(mes.event_count, 0)
        ELSE NULL
    END AS "Число оформленных мероприятий",
    CASE
        WHEN er.position_code = 1 THEN COALESCE(mes.events_amount, 0)
        ELSE NULL
    END AS "Суммарная стоимость мероприятий",
    CASE
        WHEN er.position_code = 1 THEN COALESCE(mcs.client_count, 0)
        ELSE NULL
    END AS "Количество разных клиентов",
    CASE
        WHEN er.position_code = 2 THEN COALESCE(ast.payment_count, 0)
        ELSE NULL
    END AS "Количество платежек",
    CASE
        WHEN er.position_code = 2 THEN COALESCE(ast.payments_amount, 0)
        ELSE NULL
    END AS "Сумма платежек",
    CASE
        WHEN er.position_code = 2 THEN ROUND(ast.average_payment, 2)
        ELSE NULL
    END AS "Средний размер платежки"
FROM employee_roles AS er
JOIN happy_time.employee AS e
    ON e.employee_id = er.employee_id
JOIN happy_time.job_position AS jp
    ON jp.position_code = er.position_code
LEFT JOIN manager_event_stats AS mes
    ON mes.manager_id = er.employee_id
LEFT JOIN manager_client_stats AS mcs
    ON mcs.manager_id = er.employee_id
LEFT JOIN accountant_stats AS ast
    ON ast.accountant_id = er.employee_id
ORDER BY e.employee_id, er.position_code;
