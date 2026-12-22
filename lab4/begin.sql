BEGIN;

SET search_path TO happy_time, public;

INSERT INTO job_position (position_code, position_name)
VALUES
    (1, 'Manager'),
    (2, 'Accountant'),
    (3, 'Director')
ON CONFLICT (position_code) DO UPDATE
SET position_name = EXCLUDED.position_name;

INSERT INTO price_service (service_name, description, price)
SELECT s.service_name, s.description, s.price
FROM (VALUES
    ('Ведущий', 'Проведение мероприятия', 20000.00),
    ('Украшение зала', 'Оформление помещения', 15000.00),
    ('Фотограф', 'Фотосъёмка мероприятия', 12000.00),
    ('Музыкальное сопровождение', 'Работа диджея', 18000.00),
    ('Ресторанное обслуживание', 'Организация питания', 35000.00)
) AS s(service_name, description, price)
WHERE NOT EXISTS (
    SELECT 1 FROM price_service p
    WHERE p.service_name = s.service_name
);

INSERT INTO employee (
    full_name, inn, passport_number, birth_date, gender,
    phone_number, login, password, registered_by
)
SELECT
    'Иванова Анна Сергеевна', '000000000001', '0000000001',
    '1990-05-15', 'F', '+70000000001', 'director_demo',
    'DEMO_PASSWORD_NOT_FOR_LOGIN', NULL
WHERE NOT EXISTS (
    SELECT 1 FROM employee WHERE login = 'director_demo'
);

INSERT INTO employee (
    full_name, inn, passport_number, birth_date, gender,
    phone_number, login, password, registered_by
    )
SELECT
    'Петров Илья Андреевич', '000000000002', '0000000002',
    '1997-08-21', 'M', '+70000000002', 'manager_demo',
    'DEMO_PASSWORD_NOT_FOR_LOGIN',
    (SELECT employee_id FROM employee WHERE login = 'director_demo')
WHERE NOT EXISTS (
    SELECT 1 FROM employee WHERE login = 'manager_demo'
);

INSERT INTO employee (
    full_name, inn, passport_number, birth_date, gender,
    phone_number, login, password, registered_by
)
SELECT
    'Смирнова Ольга Викторовна', '000000000003', '0000000003',
    '1993-11-02', 'F', '+70000000003', 'accountant_demo',
    'DEMO_PASSWORD_NOT_FOR_LOGIN',
    (SELECT employee_id FROM employee WHERE login = 'director_demo')
WHERE NOT EXISTS (
    SELECT 1 FROM employee WHERE login = 'accountant_demo'
);

INSERT INTO employee_position (employee_id, position_code, hire_date, dismissal_date)
SELECT e.employee_id, 1, '2025-01-10', '2025-06-30'
FROM employee e
WHERE e.login = 'director_demo'
  AND NOT EXISTS (
      SELECT 1 FROM employee_position ep
      WHERE ep.employee_id = e.employee_id
        AND ep.position_code = 1
        AND ep.hire_date = '2025-01-10'
  );

INSERT INTO employee_position (employee_id, position_code, hire_date, dismissal_date)
SELECT e.employee_id, 3, '2025-07-01', NULL
FROM employee e
WHERE e.login = 'director_demo'
  AND NOT EXISTS (
      SELECT 1 FROM employee_position ep
      WHERE ep.employee_id = e.employee_id
        AND ep.position_code = 3
        AND ep.hire_date = '2025-07-01'
  );

INSERT INTO employee_position (employee_id, position_code, hire_date, dismissal_date)
SELECT e.employee_id, 1, '2026-01-10', NULL
FROM employee e
WHERE e.login = 'manager_demo'
  AND NOT EXISTS (
      SELECT 1 FROM employee_position ep
      WHERE ep.employee_id = e.employee_id
        AND ep.position_code = 1
        AND ep.hire_date = '2026-01-10'
  );

INSERT INTO employee_position (employee_id, position_code, hire_date, dismissal_date)
SELECT e.employee_id, 2, '2026-01-10', NULL
FROM employee e
WHERE e.login = 'accountant_demo'
  AND NOT EXISTS (
      SELECT 1 FROM employee_position ep
      WHERE ep.employee_id = e.employee_id
        AND ep.position_code = 2
        AND ep.hire_date = '2026-01-10'
  );

INSERT INTO venue (venue_type, address, venue_name, area, rental_cost)
SELECT v.venue_type, v.address, v.venue_name, v.area, v.rental_cost
FROM (VALUES
    ('Территория клиента', 'Москва, ул. Новая, д. 10', NULL, NULL, NULL),
    ('Нейтральная территория', 'Москва, ул. Цветочная, д. 8', 'Зал Лотос', 250.00, 60000.00),
    ('Нейтральная территория', 'Москва, ул. Центральная, д. 12', 'Банкетный зал Ритм', 400.00, 90000.00)
) AS v(venue_type, address, venue_name, area, rental_cost)
WHERE NOT EXISTS (
    SELECT 1 FROM venue x WHERE x.address = v.address
);

INSERT INTO celebrity (real_name, stage_name, performance_profile, agent_contacts)
SELECT c.real_name, c.stage_name, c.performance_profile, c.agent_contacts
FROM (VALUES
    ('Александра Миронова', 'Мира', 'Вокальное выступление', 'Демо-агент Мира'),
    ('Артём Соколов', 'Сокол', 'Музыкальное выступление', 'Демо-агент Сокол')
) AS c(real_name, stage_name, performance_profile, agent_contacts)
WHERE NOT EXISTS (
    SELECT 1 FROM celebrity x WHERE x.real_name = c.real_name
);

INSERT INTO client (
    client_type, organization_name, organization_address,
    full_name, registration_address, passport_number
)
SELECT 'физ', NULL, NULL,
       'Кузнецова Полина Олеговна', 'Москва, ул. Новая, д. 10', '0000000101'
WHERE NOT EXISTS (
    SELECT 1 FROM client WHERE passport_number = '0000000101'
);

INSERT INTO client (
    client_type, organization_name, organization_address,
    full_name, registration_address, passport_number
)
SELECT 'физ', NULL, NULL,
       'Волков Илья Сергеевич', 'Москва, ул. Парковая, д. 4', '0000000102'
WHERE NOT EXISTS (
    SELECT 1 FROM client WHERE passport_number = '0000000102'
);

INSERT INTO client (
    client_type, organization_name, organization_address,
    full_name, registration_address, passport_number
)
SELECT 'юр', 'ООО Альфа', 'Москва, ул. Центральная, д. 5',
       NULL, NULL, NULL
WHERE NOT EXISTS (
    SELECT 1 FROM client WHERE organization_name = 'ООО Альфа'
);

INSERT INTO event (venue_id, manager_id, event_name, information)
SELECT
    (SELECT venue_id FROM venue WHERE address = 'Москва, ул. Новая, д. 10' LIMIT 1),
    (SELECT employee_id FROM employee WHERE login = 'manager_demo'),
    'День рождения Полины', 'Праздник на территории клиента'
WHERE NOT EXISTS (
    SELECT 1 FROM event WHERE event_name = 'День рождения Полины'
);

INSERT INTO event (venue_id, manager_id, event_name, information)
SELECT
    (SELECT venue_id FROM venue WHERE address = 'Москва, ул. Цветочная, д. 8' LIMIT 1),
    (SELECT employee_id FROM employee WHERE login = 'manager_demo'),
    'Свадьба Ильи и Ольги', 'Свадебный банкет в арендованном зале'
WHERE NOT EXISTS (
    SELECT 1 FROM event WHERE event_name = 'Свадьба Ильи и Ольги'
);

INSERT INTO event (venue_id, manager_id, event_name, information)
SELECT
    (SELECT venue_id FROM venue WHERE address = 'Москва, ул. Центральная, д. 12' LIMIT 1),
    (SELECT employee_id FROM employee WHERE login = 'manager_demo'),
    'Корпоратив Альфа', 'Мероприятие отменено по договору'
WHERE NOT EXISTS (
    SELECT 1 FROM event WHERE event_name = 'Корпоратив Альфа'
);

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, p.price_service_id, p.service_name, NULL,
       20000.00, TRUE, 1
FROM event e JOIN price_service p ON p.service_name = 'Ведущий'
WHERE e.event_name = 'День рождения Полины'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = 'Ведущий'
  );

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, p.price_service_id, p.service_name, NULL,
       12000.00, TRUE, 1
FROM event e JOIN price_service p ON p.service_name = 'Фотограф'
WHERE e.event_name = 'День рождения Полины'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = 'Фотограф'
  );

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, NULL, 'Сладкий стол', 'Индивидуальный заказ',
       8000.00, FALSE, 1
FROM event e
WHERE e.event_name = 'День рождения Полины'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = 'Сладкий стол'
  );

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, p.price_service_id, p.service_name, NULL,
       p.price, TRUE, 1
FROM event e JOIN price_service p ON p.service_name IN ('Украшение зала', 'Фотограф', 'Ресторанное обслуживание')
WHERE e.event_name = 'Свадьба Ильи и Ольги'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = p.service_name
  );

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, p.price_service_id, p.service_name, NULL,
       p.price, TRUE, 1
FROM event e JOIN price_service p ON p.service_name = 'Музыкальное сопровождение'
WHERE e.event_name = 'Корпоратив Альфа'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = p.service_name
  );

INSERT INTO selected_service (
    event_id, price_service_id, service_name, service_comment,
    current_price, is_standard, quantity
)
SELECT e.event_id, NULL, 'Брендированные сувениры', 'Индивидуальный заказ',
       25000.00, FALSE, 1
FROM event e
WHERE e.event_name = 'Корпоратив Альфа'
  AND NOT EXISTS (
      SELECT 1 FROM selected_service s
      WHERE s.event_id = e.event_id AND s.service_name = 'Брендированные сувениры'
  );

INSERT INTO celebrity_participation (event_id, celebrity_id, fee)
SELECT e.event_id, c.celebrity_id, 28000.00
FROM event e, celebrity c
WHERE e.event_name = 'День рождения Полины'
  AND c.real_name = 'Александра Миронова'
ON CONFLICT (event_id, celebrity_id) DO NOTHING;

INSERT INTO celebrity_participation (event_id, celebrity_id, fee)
SELECT e.event_id, c.celebrity_id, 45000.00
FROM event e, celebrity c
WHERE e.event_name = 'Свадьба Ильи и Ольги'
  AND c.real_name = 'Артём Соколов'
ON CONFLICT (event_id, celebrity_id) DO NOTHING;

INSERT INTO contract (
    contract_number, category_id, client_id, parent_contract_number,
    contract_type, signed_at, terminated_at, penalty
)
VALUES
    (1001,
     (SELECT event_id FROM event WHERE event_name = 'День рождения Полины' LIMIT 1),
     (SELECT client_id FROM client WHERE passport_number = '0000000101' LIMIT 1),
     NULL, 'основной', '2026-09-01', NULL, 5000.00),
    (2001,
     (SELECT event_id FROM event WHERE event_name = 'Свадьба Ильи и Ольги' LIMIT 1),
     (SELECT client_id FROM client WHERE passport_number = '0000000102' LIMIT 1),
     NULL, 'основной', '2026-09-10', NULL, 10000.00),
    (3001,
     (SELECT event_id FROM event WHERE event_name = 'Корпоратив Альфа' LIMIT 1),
     (SELECT client_id FROM client WHERE organization_name = 'ООО Альфа' LIMIT 1),
     NULL, 'основной', '2026-09-15', '2026-10-01', 5000.00)
ON CONFLICT (contract_number) DO NOTHING;

INSERT INTO contract (
    contract_number, category_id, client_id, parent_contract_number,
    contract_type, signed_at, terminated_at, penalty
)
VALUES
    (1002,
     (SELECT celebrity_id FROM celebrity WHERE real_name = 'Александра Миронова' LIMIT 1),
     (SELECT client_id FROM client WHERE passport_number = '0000000101' LIMIT 1),
     1001, 'дополнительный', '2026-09-01', NULL, 2000.00),
    (2002,
     (SELECT venue_id FROM venue WHERE address = 'Москва, ул. Цветочная, д. 8' LIMIT 1),
     (SELECT client_id FROM client WHERE passport_number = '0000000102' LIMIT 1),
     2001, 'дополнительный', '2026-09-10', NULL, 6000.00),
    (2003,
     (SELECT celebrity_id FROM celebrity WHERE real_name = 'Артём Соколов' LIMIT 1),
     (SELECT client_id FROM client WHERE passport_number = '0000000102' LIMIT 1),
     2001, 'дополнительный', '2026-09-10', NULL, 4500.00),
    (3002,
     (SELECT venue_id FROM venue WHERE address = 'Москва, ул. Центральная, д. 12' LIMIT 1),
     (SELECT client_id FROM client WHERE organization_name = 'ООО Альфа' LIMIT 1),
     3001, 'дополнительный', '2026-09-15', '2026-10-01', 5000.00)
ON CONFLICT (contract_number) DO NOTHING;

INSERT INTO payment_document (
    document_number, contract_number, accountant_id,
    payment_date, amount, document_type
)
VALUES
    (5001, 1001, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-02', 15000.00, 'входящий'),
    (5002, 1001, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-03', 25000.00, 'входящий'),
    (5003, 1002, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-03', 28000.00, 'входящий'),
    (5004, 2001, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-11', 62000.00, 'входящий'),
    (5005, 2002, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-11', 60000.00, 'входящий'),
    (5006, 2003, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-12', 45000.00, 'входящий'),
    (5007, 3001, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-09-16', 30000.00, 'входящий'),
    (5008, 3001, (SELECT employee_id FROM employee WHERE login = 'accountant_demo'),
     '2026-10-02', 25000.00, 'исходящий')
ON CONFLICT (document_number) DO NOTHING;

COMMIT;
