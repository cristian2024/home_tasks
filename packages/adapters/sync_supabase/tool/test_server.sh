#!/bin/sh
# Ejecuta los tests de contrato contra un Postgres y un PostgREST de verdad,
# los dos programas con los que Supabase sirve la API de datos. Necesita
# Docker. Borra los contenedores al terminar.
set -eu
cd "$(dirname "$0")/.."

NAME="sync-supabase-test-$$"
POSTGRES_IMAGE="postgres:17-alpine"
POSTGREST_IMAGE="postgrest/postgrest:v13.0.7"

clean_up() {
  docker rm -f "$NAME-api" "$NAME-db" >/dev/null 2>&1 || true
  docker network rm "$NAME" >/dev/null 2>&1 || true
}
trap clean_up EXIT

wait_for() {
  tries=0
  until "$@" >/dev/null 2>&1; do
    tries=$((tries + 1))
    if [ "$tries" -gt 120 ]; then
      echo "No arrancó a tiempo: $*" >&2
      exit 1
    fi
    sleep 0.5
  done
}

run_sql() {
  docker exec -i "$NAME-db" \
    psql -q -v ON_ERROR_STOP=1 -h 127.0.0.1 -U postgres <"$1"
}

docker network create "$NAME" >/dev/null
docker run -d --name "$NAME-db" --network "$NAME" \
  -e POSTGRES_PASSWORD=test "$POSTGRES_IMAGE" >/dev/null
# Por TCP: durante la instalación solo escucha en el socket.
wait_for docker exec "$NAME-db" pg_isready -h 127.0.0.1 -U postgres
run_sql server/test_roles.sql
# Dos veces: el README dice que se puede repetir.
run_sql server/home_tasks_mailbox.sql
run_sql server/home_tasks_mailbox.sql

docker run -d --name "$NAME-api" --network "$NAME" -p 127.0.0.1::3000 \
  -e PGRST_DB_URI="postgres://authenticator:test@$NAME-db:5432/postgres" \
  -e PGRST_DB_SCHEMAS=public -e PGRST_DB_ANON_ROLE=anon \
  "$POSTGREST_IMAGE" >/dev/null
URL="http://$(docker port "$NAME-api" 3000/tcp | head -1)"
wait_for curl -fsS "$URL/"

SYNC_SUPABASE_REST_URL="$URL" SYNC_SUPABASE_KEY=test \
  dart test test/server_test.dart "$@"
run_sql server/test_security.sql
echo "Permisos: correctos."
