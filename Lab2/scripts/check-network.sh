#!/bin/sh
set -eu

echo 'Контейнеры в каждой сети:'
docker network inspect \
  --format '{{.Name}}: {{range .Containers}}{{.Name}} {{end}}' \
  kadr-lab2_application kadr-lab2_database

db_ip=$(docker inspect \
  --format '{{(index .NetworkSettings.Networks "kadr-lab2_database").IPAddress}}' \
  kadr-lab2-db-1)
: "${db_ip:?Не удалось получить IP базы}"

printf '\nfrontend → backend:3000/api/health\n'
docker compose --env-file .env.docker exec -T frontend \
  wget -qO- http://backend:3000/api/health
printf '\n'

probe() {
  printf '\n%s → PostgreSQL (%s:5432)\n' "$1" "$db_ip"
  result=0
  docker run --rm --pull=never --network "container:kadr-lab2-$1-1" \
    --entrypoint pg_isready postgres:17-alpine \
    -h "$db_ip" -p 5432 -t 3 || result=$?
  printf 'Получен код %s, ожидаем %s\n' "$result" "$2"
  [ "$result" -eq "$2" ]
}

probe backend 0
probe frontend 2
echo 'Проверка сетевой изоляции пройдена.'
