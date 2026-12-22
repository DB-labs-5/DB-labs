EXPLAIN (ANALYZE, BUFFERS)


WITH RECURSIVE
params AS (
    SELECT
        DATE(DATE_TRUNC('year', CURRENT_DATE) - INTERVAL '1 year') AS first_month,
        DATE(DATE_TRUNC('month', CURRENT_DATE)) AS last_month
), months AS (
    SELECT first_month AS month_start
    FROM params
    UNION ALL
    SELECT DATE(m.month_start + INTERVAL '1 month')
    FROM months AS m
    CROSS JOIN params AS p
    WHERE m.month_start < p.last_month
    
-- ), service_totals AS (
--     SELECT event_id, SUM(current_price * quantity) AS services_amount
--     FROM happy_time.selected_service
--     GROUP BY event_id
-- ), celebrity_totals AS (
--     SELECT event_id, SUM(fee) AS celebrities_amount
--     FROM happy_time.celebrity_participation
--     GROUP BY event_id

), period_events AS (
    --отбираем мероприятия за период отчёта
    SELECT
        e.event_id,
        e.venue_id,
        DATE(DATE_TRUNC('month', e.event_date)) AS month_start
    FROM happy_time.event AS e
    CROSS JOIN params AS p
    WHERE e.event_date >= p.first_month
      AND e.event_date < p.last_month + INTERVAL '1 month'
), event_totals AS (
    SELECT
        e.event_id,
        -- e.event_date,
        e.month_start,
        COALESCE(s.services_amount, 0) + COALESCE(v.rental_cost, 0) + COALESCE(c.celebrities_amount, 0) AS total_cost
    -- FROM happy_time.event AS e
    FROM period_events AS e
    JOIN happy_time.venue AS v ON v.venue_id = e.venue_id
    -- LEFT JOIN service_totals AS s ON s.event_id = e.event_id
    LEFT JOIN LATERAL (
        SELECT SUM(ss.current_price * ss.quantity) AS services_amount
        FROM happy_time.selected_service AS ss
        WHERE ss.event_id = e.event_id
    ) AS s ON true

    -- LEFT JOIN celebrity_totals AS c ON c.event_id = e.event_id
    LEFT JOIN LATERAL (
        SELECT SUM(cp.fee) AS celebrities_amount
        FROM happy_time.celebrity_participation AS cp
        WHERE cp.event_id = e.event_id
    ) AS c ON true
),
monthly_totals AS (
    SELECT
        m.month_start,
        COUNT(e.event_id) AS event_count,
        COALESCE(SUM(e.total_cost), 0) AS total_cost,
        ROUND(COALESCE(AVG(e.total_cost), 0), 2) AS average_cost
    FROM months AS m
    -- LEFT JOIN event_totals AS e
    --     ON e.event_date >= m.month_start
    --    AND e.event_date < m.month_start + INTERVAL '1 month'
    LEFT JOIN event_totals AS e ON e.month_start = m.month_start
    GROUP BY m.month_start

), monthly_services AS (
    SELECT
        -- m.month_start,
        e.month_start,
        s.service_name,
        COUNT(s.selected_service_id) AS usage_count

    -- FROM months AS m
    -- LEFT JOIN happy_time.event AS e
    --     ON e.event_date >= m.month_start
    --    AND e.event_date < m.month_start + INTERVAL '1 month'
    FROM period_events AS e

    -- LEFT JOIN happy_time.selected_service AS s ON s.event_id = e.event_id
    JOIN happy_time.selected_service AS s ON s.event_id = e.event_id

    -- WHERE e.event_id IS NOT NULL
    -- GROUP BY m.month_start, s.service_name
    GROUP BY e.month_start, s.service_name
    -- HAVING COUNT(s.selected_service_id) > 0
), service_ranks AS (

    SELECT
        month_start,
        service_name,
        usage_count,
        DENSE_RANK() OVER (PARTITION BY month_start ORDER BY usage_count DESC) AS popularity_rank
    FROM monthly_services
),  popular_services AS (
    SELECT
        month_start,
        MIN(service_name) AS service_name,
        MAX(usage_count) AS usage_count
    FROM service_ranks
    WHERE popularity_rank = 1
    GROUP BY month_start
),monthly_changes AS (
    SELECT
        month_start,
        event_count,
        total_cost,
        average_cost,
        LAG(total_cost) OVER (ORDER BY month_start) AS previous_cost
    FROM monthly_totals
)
SELECT
    mc.month_start AS "Месяц",
    mc.event_count AS "Количество мероприятий",
    mc.total_cost AS "Стоимость мероприятий",
    mc.average_cost AS "Средняя стоимость",
    CASE
        WHEN mc.previous_cost IS NULL OR mc.previous_cost = 0 THEN '-'
        ELSE CAST(ROUND(100.0 * (mc.total_cost - mc.previous_cost)/ mc.previous_cost, 2) AS TEXT)
    END AS "Изменение в процентах",
    COALESCE(ps.service_name, '-') AS "Популярная услуга",
    COALESCE(ps.usage_count, 0) AS "Сколько раз оформлена"
FROM monthly_changes AS mc
LEFT JOIN popular_services AS ps ON ps.month_start = mc.month_start
ORDER BY mc.month_start;
