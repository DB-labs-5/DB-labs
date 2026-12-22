

WITH managers AS (
    SELECT DISTINCT 
      e.employee_id, 
      e.full_name
    FROM happy_time.employee AS e
    JOIN happy_time.employee_position AS ep
        ON ep.employee_id = e.employee_id
    WHERE ep.position_code = 1
), contract_managers AS (
    SELECT 
    ct.client_id, 
    e.manager_id, 
    ct.contract_number
    FROM happy_time.contract AS ct
    JOIN happy_time.contract AS main
        ON main.contract_number = CASE
                                      WHEN ct.contract_type = 'основной' THEN ct.contract_number
                                      ELSE ct.parent_contract_number
                                  END
       AND main.contract_type = 'основной'
    JOIN happy_time.event AS e 
    ON e.event_id = main.category_id
), contract_counts AS (
    SELECT 
    client_id, 
    manager_id, 
    COUNT(*) AS contract_count
    FROM contract_managers
    GROUP BY client_id, manager_id
)
SELECT
    c.client_id || ' - ' || COALESCE(c.full_name, c.organization_name) AS client,
    m.employee_id || ' - ' || m.full_name AS manager,
    COALESCE(cc.contract_count, 0) AS contract_count
FROM happy_time.client AS c
CROSS JOIN managers AS m
LEFT JOIN contract_counts AS cc
    ON cc.client_id = c.client_id AND cc.manager_id = m.employee_id
ORDER BY c.client_id, m.employee_id

\crosstabview 1 2 3 
