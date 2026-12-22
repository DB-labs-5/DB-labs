

--поиск услуг по мероприятию
CREATE INDEX services_event_cover
ON happy_time.selected_service(event_id)
INCLUDE (current_price, quantity, service_name, selected_service_id);

--выбор меро за отчетный период
CREATE INDEX event_date_cover
ON happy_time.event(event_date) 
INCLUDE(event_id,venue_id);

--поиск основных договоров по дате подписания
CREATE INDEX main_signed_cover
ON happy_time.contract(signed_at)
INCLUDE(contract_number, category_id)
WHERE contract_type='основной';

--поиск доп договоров 
CREATE INDEX extra_parent_cover
ON happy_time.contract(parent_contract_number)
INCLUDE(contract_number, signed_at)
WHERE contract_type='дополнительный';

--входящие платежи договора за месяц.
CREATE INDEX incoming_contract_date_cover
ON happy_time.payment_document(contract_number, payment_date)
INCLUDE(amount) 
WHERE document_type='входящий';


ANALYZE;
