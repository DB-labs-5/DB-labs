#!/bin/bash

set -e
cd "$(dirname "$0")"

db=happy_time_lab4

# Удаляем старую базу, если нужно её пересоздать
if [ "$1" = "--rebuild" ]; then
    sudo -u postgres dropdb --if-exists "$db"
fi

# Создаём базу и загружаем начальные данные
sudo -u postgres createdb --encoding=UTF8 --template=template0 "$db"
sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d "$db" < ddl.sql
sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d "$db" < begin.sql

# Генерируем и загружаем тестовые данные
python3 generator.py 200
sudo -u postgres psql -X -v ON_ERROR_STOP=1 -d "$db" < test_data.sql