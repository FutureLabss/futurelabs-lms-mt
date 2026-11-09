#!/usr/bin/env bash
# Repeatable data move. Rehearse on staging at least twice before the real cut-over.
#   OLD_HOST=db.<old-ref>.supabase.co OLD_USER=postgres OLD_PASS=... \
#   NEW_DB_URL=postgresql://postgres:...@db.<new-ref>.supabase.co:5432/postgres \
#   FUTURELABS_EMAIL_FROM='FutureLabs <hello@example.com>' ./run.sh
set -euo pipefail
cd "$(dirname "$0")"
: "${OLD_HOST:?}" "${OLD_USER:?}" "${OLD_PASS:?}" "${NEW_DB_URL:?}" "${FUTURELABS_EMAIL_FROM:?}"

PSQL=(psql "$NEW_DB_URL" -v ON_ERROR_STOP=1 -X)
stamp=$(date +%Y%m%d-%H%M%S); log="logs/$stamp"; mkdir -p "$log"

step() { echo "▶ $1"; "${PSQL[@]}" "${@:2}" -f "$1" | tee "$log/${1%.sql}.out"; }

step 00_setup_fdw.sql -v old_host="$OLD_HOST" -v old_port="${OLD_PORT:-5432}" -v old_db=postgres -v old_user="$OLD_USER" -v old_pass="$OLD_PASS"
step 10_users.sql
step 20_hubs_memberships.sql
step 30_settings_counters.sql -v futurelabs_email_from="$FUTURELABS_EMAIL_FROM"

for m in 4[0-9]_module_*.sql; do
  step "$m"
  step 50_validate.sql
  grep -q 'INVALID' "$log/50_validate.out" && { echo "✖ validation failed after $m"; exit 1; }
done

step 60_reconcile.sql
grep -q 'BLOCKED' "$log/60_reconcile.out" && { echo "✖ reconciliation failed — do not cut over"; exit 1; }
echo "✔ data move complete. Next: storage copy and the monthly finance diff (see README). Logs in $log"
