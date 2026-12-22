import random
import sys
from datetime import date, timedelta
from pathlib import Path


class SQLExpression:
    def __init__(self, text):
        self.text = text



def sql_value(value):
    if isinstance(value, SQLExpression):
        return value.text
    if value is None:
        return "NULL"
    if isinstance(value, bool):
        return "TRUE" if value else "FALSE"
    if isinstance(value, (int, float)):
        return str(value)
    if isinstance(value, date):
        return "'" + value.isoformat() + "'"
    return "'" + str(value).replace("'", "''") + "'"


def lookup(table, id_column, search_column, search_value):
    return SQLExpression(
        f"(SELECT {id_column} FROM {table} " f"WHERE {search_column} = {sql_value(search_value)})")


def write_insert(file, table, columns, rows):
    if not rows:
        return
    file.write(f"INSERT INTO {table} ({', '.join(columns)})\nVALUES\n")
    file.write(",\n".join("    (" + ", ".join(sql_value(value) for value in row) + ")" for row in rows))
    file.write(";\n\n")


def divide_payment(total, parts):
    if parts == 1:
        return [total]
    first = total * random.choice([25, 40, 50, 60]) // 100
    return [first, total - first]


def main():
    count = int(sys.argv[1]) if len(sys.argv) > 1 else 100
    if count < 1 or count > 5000:
        raise SystemExit("Количество мероприятий должно быть от 1 до 5000")

    random.seed(23)
    output = Path(__file__).with_name("test_data.sql")
    clients_count = max(20, count // 2)
    venues_count = max(15, count // 3)
    celebrities_count = max(10, count // 8)

    new_services = [
        ("Видеосъёмка", "Видеосъёмка мероприятия", 22000),
        ("Аниматор", "Развлекательная программа", 9000),
        ("Сценическое освещение", "Аренда и настройка света", 16000),
        ("Разработка сценария", "Подготовка индивидуального сценария", 7000),
        ("Транспорт", "Транспортное обеспечение", 11000),
    ]
    services = [
        ("Ведущий", 20000),
        ("Украшение зала", 15000),
        ("Фотограф", 12000),
        ("Музыкальное сопровождение", 18000),
        ("Ресторанное обслуживание", 35000),
    ] + [(name, price) for name, _, price in new_services]

    manager_logins = ["manager_demo"]
    accountant_logins = ["accountant_demo"]
    employee_rows = []
    position_rows = []

    for i in range(1, 13):
        login = f"gen_employee_{i:03d}"
        role = 1 if i <= 8 else (2 if i <= 11 else 3)
        if role == 1:
            manager_logins.append(login)
        if role == 2:
            accountant_logins.append(login)
        employee_rows.append((f"Тестовый сотрудник №{i:03d}", f"9{i:011d}", f"8{i:09d}",
            date(1985 + i % 15, (i % 12) + 1, (i % 25) + 1), "M" if i % 2 else "F", f"+79{i:09d}",
            login, "DEMO_PASSWORD", lookup("employee", "employee_id", "login", "director_demo"),))
        emp = lookup("employee", "employee_id", "login", login)
        if i in (3, 7, 10):
            former_role = 2 if role == 1 else 1
            position_rows.append((emp, former_role, date(2024, 1, 10), date(2025, 12, 31)))
        position_rows.append((emp, role, date(2026, 1, 10), None))

    venue_rows = []
    venues = []
    for i in range(1, venues_count + 1):
        neutral = i % 3 != 0
        owner_index = None
        if neutral:
            address = f"Москва, Янтарная улица, дом {1000 + i}"
        else:
            owner_index = ((i // 3) - 1) % clients_count
            client_number = owner_index + 1
            street = "Деловая" if client_number % 3 == 0 else "Жилая"
            address = f"Москва, {street} улица, дом {client_number}"
        rental_cost = random.randrange(20000, 95001, 5000) if neutral else None
        venue_rows.append(("Нейтральная территория" if neutral else "Территория клиента", address,
            f"Название помещения №{i:03d}" if neutral else None, random.randrange(80, 501, 20) if neutral else None, rental_cost,))
        venues.append((address, neutral, rental_cost, owner_index))

    celebrity_rows = []
    celebrities = []
    for i in range(1, celebrities_count + 1):
        name = f"Знаменитость №{i:03d}"
        celebrity_rows.append((name, f"Артист {i:03d}", random.choice(["Вокал", "Танцы", "Музыка", "Шоу-программа"]), f"+7999{i:07d}",))
        celebrities.append(name)

    client_rows = []
    clients = []
    for i in range(1, clients_count + 1):
        if i % 3 == 0:
            company = f"ООО Компания {i:03d}"
            client_rows.append(("юр", company, f"Москва, Деловая улица, дом {i}", None, None, None))
            clients.append(("organization_name", company))
        else:
            passport = f"7{i:09d}"
            client_rows.append(("физ", None, None,f"Клиент №{i:03d}", f"Москва, Жилая улица, дом {i}", passport))
            clients.append(("passport_number", passport))

    event_rows = []
    selected_rows = []
    participation_rows = []
    main_contract_rows = []
    extra_contract_rows = []
    payment_rows = []
    document_number = 500001

    for i in range(1, count + 1):
        event_name = f"Мероприятие №{i:05d}" 
        venue_address, is_neutral, rent, owner_index = random.choice(venues)
        client_column, client_value = (random.choice(clients) if owner_index is None else clients[owner_index])
        manager_login = random.choice(manager_logins)
        accountant_login = random.choice(accountant_logins)
        signed = date(2026, 1, 1) + timedelta(days=random.randint(0, 220))
        planned = signed + timedelta(days=random.randint(25, 70))
        status = "неоплата" if i % 17 == 0 else ("отмена" if i % 11 == 0 else "оплачено")
        if status == "неоплата":
            client_owned = [v for v in venues if not v[1]]
            venue_address, is_neutral, rent, owner_index = random.choice(client_owned)
            client_column, client_value = clients[owner_index]
        terminated = signed + timedelta(days=16 if status == "неоплата" else 12) if status != "оплачено" else None

        venue_id = lookup("venue", "venue_id", "address", venue_address)
        event_id = lookup("event", "event_id", "event_name", event_name)
        client_id = lookup("client", "client_id", client_column, client_value)

        event_rows.append((venue_id, lookup("employee", "employee_id", "login", manager_login),
            event_name, f"Дата мероприятия: {planned.isoformat()}; статус: {status}",))

        used_services = random.sample(services, random.randint(2, 4))
        service_total = 0
        for name, price in used_services:
            qty = random.randint(1, 3)
            selected_rows.append((event_id, lookup("price_service", "price_service_id", "service_name", name), name, None, price, True, qty,))
            service_total += price * qty

        if i % 4 == 0:
            custom_price = random.randrange(5000, 16001, 1000)
            selected_rows.append((event_id, None, f"Индивидуальная услуга для события {i:05d}", "По запросу клиента", custom_price, False, 1,))
            service_total += custom_price

        invited = []
        if status != "неоплата" and i % 3 == 0:
            invited = random.sample(celebrities, 2 if i % 15 == 0 else 1)
        fees = []
        for celebrity_name in invited:
            fee = random.randrange(20000, 40001, 5000)
            fees.append((celebrity_name, fee))
            participation_rows.append((event_id, lookup("celebrity", "celebrity_id", "real_name", celebrity_name), fee))

        main_number = 100000 + i * 10
        penalty = 5000
        main_contract_rows.append((main_number, event_id, client_id, None, "основной", signed, terminated, penalty))

        payment_days = [1, 3]
        if status == "неоплата":
            paid_amounts = [service_total * 35 // 100]
        else:
            paid_amounts = divide_payment(service_total, 2 if i % 2 else 1)
        for idx, amount in enumerate(paid_amounts):
            payment_rows.append((document_number, main_number, lookup("employee", "employee_id", "login", accountant_login), signed + timedelta(days=payment_days[idx]), amount, "входящий"))
            document_number += 1

        if terminated is not None:
            amount_in = sum(paid_amounts)
            refund = max(0, amount_in - penalty)
            if refund > 0:
                payment_rows.append((document_number, main_number, lookup("employee", "employee_id", "login", accountant_login), terminated + timedelta(days=1), refund, "исходящий"))
                document_number += 1

        if is_neutral:
            rent_number = main_number + 1
            rent_penalty = 3000
            extra_contract_rows.append((rent_number, venue_id, client_id, main_number, "дополнительный", signed, terminated, rent_penalty))
            payment_rows.append((document_number, rent_number, lookup("employee", "employee_id", "login", accountant_login), signed + timedelta(days=2), rent, "входящий"))
            document_number += 1
            if status == "отмена" and rent > rent_penalty:
                payment_rows.append((document_number, rent_number, lookup("employee", "employee_id", "login", accountant_login),
                    terminated + timedelta(days=1), rent - rent_penalty, "исходящий"))
                document_number += 1

        for pos, (celebrity_name, fee) in enumerate(fees, start=2):
            celebrity_number = main_number + pos
            extra_contract_rows.append((celebrity_number, lookup("celebrity", "celebrity_id", "real_name", celebrity_name),
                client_id, main_number, "дополнительный", signed, terminated, 2000))
            payment_rows.append((document_number, celebrity_number, lookup("employee", "employee_id", "login", accountant_login), signed + timedelta(days=2), fee, "входящий"))
            document_number += 1

    with output.open("w", encoding="utf-8") as file:
        file.write("BEGIN;\n\nSET search_path TO happy_time, public;\n\n")
        write_insert(file, "price_service",
                     ["service_name", "description", "price"], new_services)
        write_insert(file, "employee",
                     ["full_name", "inn", "passport_number", "birth_date", "gender",
                      "phone_number", "login", "password", "registered_by"], employee_rows)
        write_insert(file, "employee_position",
                     ["employee_id", "position_code", "hire_date", "dismissal_date"], position_rows)
        write_insert(file, "venue",
                     ["venue_type", "address", "venue_name", "area", "rental_cost"], venue_rows)
        write_insert(file, "celebrity",
                     ["real_name", "stage_name", "performance_profile", "agent_contacts"], celebrity_rows)
        write_insert(file, "client",
                     ["client_type", "organization_name", "organization_address",
                      "full_name", "registration_address", "passport_number"], client_rows)
        write_insert(file, "event",
                     ["venue_id", "manager_id", "event_name", "information"], event_rows)
        write_insert(file, "selected_service",
                     ["event_id", "price_service_id", "service_name", "service_comment",
                      "current_price", "is_standard", "quantity"], selected_rows)
        write_insert(file, "celebrity_participation",
                     ["event_id", "celebrity_id", "fee"], participation_rows)
        write_insert(file, "contract",
                     ["contract_number", "category_id", "client_id", "parent_contract_number",
                      "contract_type", "signed_at", "terminated_at", "penalty"], main_contract_rows)
        write_insert(file, "contract",
                     ["contract_number", "category_id", "client_id", "parent_contract_number",
                      "contract_type", "signed_at", "terminated_at", "penalty"], extra_contract_rows)
        write_insert(file, "payment_document",
                     ["document_number", "contract_number", "accountant_id",
                      "payment_date", "amount", "document_type"], payment_rows)
        file.write("COMMIT;\n")

    print(f"Создан файл: {output}")
    print(f"Тестовых мероприятий: {count}")
    print(f"Клиентов: {len(client_rows)}; помещений: {len(venue_rows)}; знаменитостей: {len(celebrity_rows)}")
    print(f"Выбранных услуг: {len(selected_rows)}; договоров: {len(main_contract_rows) + len(extra_contract_rows)}")
    print(f"Платёжных документов: {len(payment_rows)}")

if __name__ == "__main__":
    main()
