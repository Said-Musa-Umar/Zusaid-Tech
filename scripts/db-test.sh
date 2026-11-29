#!/usr/bin/env bash
# -----------------------------------------------------------------------------
# Run the database test suite.
#
#   scripts/db-test.sh                 # throwaway local PostgreSQL cluster
#   DATABASE_URL=postgres://... scripts/db-test.sh   # an existing EMPTY database
#
# The throwaway mode needs PostgreSQL 15+ server binaries (initdb, pg_ctl) and
# applies scripts/local-db/supabase_shim.sql to stand in for Supabase Auth.
# When DATABASE_URL is set, the shim is applied too, so point it only at a
# disposable database — never at a Supabase project.
# -----------------------------------------------------------------------------
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MIGRATIONS_DIR="$ROOT/supabase/migrations"
TESTS_DIR="$ROOT/supabase/tests"
SHIM="$ROOT/scripts/local-db/supabase_shim.sql"

PSQL_OPTS=(-X -q -v ON_ERROR_STOP=1 --no-psqlrc)
cleanup() { :; }
trap 'cleanup' EXIT

if [[ -z "${DATABASE_URL:-}" ]]; then
  PG_BIN="${PG_BIN:-$(dirname "$(command -v initdb 2>/dev/null || ls -d /usr/lib/postgresql/*/bin/initdb 2>/dev/null | sort -V | tail -1)")}"
  [[ -x "$PG_BIN/initdb" ]] || { echo "initdb not found; set PG_BIN or DATABASE_URL" >&2; exit 2; }

  TMP="$(mktemp -d)"
  PORT="${PGTEST_PORT:-54329}"
  RUN_AS=()
  if [[ "$(id -u)" == "0" ]]; then
    # PostgreSQL refuses to run as root; use the postgres OS user.
    chown postgres "$TMP"
    RUN_AS=(runuser -u postgres --)
  fi

  "${RUN_AS[@]}" "$PG_BIN/initdb" -D "$TMP/data" -U postgres -A trust --no-sync >/dev/null
  "${RUN_AS[@]}" "$PG_BIN/pg_ctl" -D "$TMP/data" -o "-p $PORT -k $TMP -c listen_addresses=''" -l "$TMP/log" -w start >/dev/null
  cleanup() {
    "${RUN_AS[@]}" "$PG_BIN/pg_ctl" -D "$TMP/data" -m immediate stop >/dev/null 2>&1 || true
    rm -rf "$TMP"
  }
  DATABASE_URL="postgresql://postgres@/postgres?host=$TMP&port=$PORT"
fi

run_sql() { psql "${PSQL_OPTS[@]}" "$DATABASE_URL" -f "$1"; }

echo "→ Supabase shim"
run_sql "$SHIM"

for f in "$MIGRATIONS_DIR"/*.sql; do
  echo "→ migration $(basename "$f")"
  run_sql "$f"
done

echo "→ test harness"
run_sql "$TESTS_DIR/000_harness.sql"

passed=0
for f in "$TESTS_DIR"/[0-9][0-9][0-9]_*.sql; do
  [[ "$(basename "$f")" == "000_harness.sql" ]] && continue
  echo "→ $(basename "$f")"
  out="$(psql "${PSQL_OPTS[@]}" "$DATABASE_URL" -f "$f" 2>&1)" || { echo "$out" >&2; echo "✗ $(basename "$f") failed" >&2; exit 1; }
  n="$(grep -c 'NOTICE:  ok - ' <<<"$out" || true)"
  passed=$((passed + n))
  grep 'NOTICE:  ok - ' <<<"$out" | sed 's/^.*NOTICE:  /   /'
done

# Shared handle fixture: proves the TypeScript mirror and the database agree.
if command -v node >/dev/null 2>&1; then
  echo "→ handle fixture (shared with packages/domain)"
  out="$(node "$ROOT/scripts/gen-handle-fixture-sql.mjs" | psql "${PSQL_OPTS[@]}" "$DATABASE_URL" 2>&1)" \
    || { echo "$out" >&2; echo "✗ handle fixture failed" >&2; exit 1; }
  n="$(grep -c 'NOTICE:  ok - ' <<<"$out" || true)"
  passed=$((passed + n))
  echo "   ok - $n fixture cases agree"
elif [[ "${CI:-}" == "true" ]]; then
  echo "✗ node is required in CI to run the shared handle fixture" >&2; exit 1
else
  echo "! node not found: skipped the shared handle fixture" >&2
fi

echo "✓ all database tests passed ($passed assertions)"
