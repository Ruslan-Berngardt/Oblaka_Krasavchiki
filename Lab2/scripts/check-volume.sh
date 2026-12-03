#!/bin/sh
set -eu
cd "$(dirname "$0")/.."

printf '\n%s\n' "${1:-Проверка}"
docker inspect --format 'ID контейнера: {{printf "%.12s" .Id}} | Том: {{range .Mounts}}{{if eq .Destination "/var/lib/postgresql/data"}}{{.Name}}{{end}}{{end}}' kadr-lab2-db-1

docker compose --env-file .env.docker exec -T db \
  sh -c 'exec psql -X -P pager=off -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' <<'SQL'
SELECT id, rating, text
FROM reviews
WHERE text LIKE 'LAB2-VOLUME-06:%'
ORDER BY id;
SQL
