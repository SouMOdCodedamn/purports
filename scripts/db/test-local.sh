#!/usr/bin/env bash
# Builds a throwaway database from the migrations and seed, then runs every pgTAP test.
#
# Needs: Postgres 15+ with pgTAP, pg_prove, and a Postgres role for your user that can
# create databases (see docs/modules/01-foundation.md). The same script runs in CI.
set -euo pipefail

DB="${PURPORTS_TEST_DB:-purports_test}"
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PSQL=(psql -X -q -v ON_ERROR_STOP=1 -d "$DB")

echo "Creating a fresh database: $DB"
dropdb --if-exists "$DB"
createdb "$DB"

"${PSQL[@]}" -f "$ROOT/scripts/db/supabase-shim.sql"

for migration in "$ROOT"/supabase/migrations/*.sql; do
  echo "Applying $(basename "$migration")"
  "${PSQL[@]}" -f "$migration"
done

echo "Loading seed"
"${PSQL[@]}" -f "$ROOT/supabase/seed.sql"

echo "Running tests"
pg_prove -d "$DB" --ext .sql -r "$ROOT/supabase/tests"
