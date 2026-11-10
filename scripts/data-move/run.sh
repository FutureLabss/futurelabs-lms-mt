#!/usr/bin/env bash
# Repeatable data move into a FRESH new project. Rehearse on staging at least twice
# before the real cut-over.
#   OLD_HOST=db.<old-ref>.supabase.co OLD_USER=postgres OLD_PASS=... \
#   NEW_DB_URL=postgresql://postgres:...@db.<new-ref>.supabase.co:5432/postgres \
#   FUTURELABS_EMAIL_FROM='FutureLabs <hello@example.com>' #   OLD_SUPABASE_URL=https://<old-ref>.supabase.co NEW_SUPABASE_URL=https://<new-ref>.supabase.co #   [OLD_SERVICE_ROLE_KEY=... NEW_SERVICE_ROLE_KEY=...  to copy storage objects too] ./run.sh
set -euo pipefail
cd "$(dirname "$0")"
: "${OLD_HOST:?}" "${OLD_USER:?}" "${OLD_PASS:?}" "${NEW_DB_URL:?}" "${FUTURELABS_EMAIL_FROM:?}"
: "${OLD_SUPABASE_URL:?}" "${NEW_SUPABASE_URL:?}"

# The old project is only ever read. Never write into it.
PRODUCTION_REF=ozjxktxbzhkujavmzjrf
case "$NEW_DB_URL$NEW_SUPABASE_URL" in *"$PRODUCTION_REF"*) echo "✖ the target is the production project"; exit 1;; esac

PSQL=(psql "$NEW_DB_URL" -v ON_ERROR_STOP=1 -X)
stamp=$(date +%Y%m%d-%H%M%S); log="logs/$stamp"; mkdir -p "$log"

step() { echo "▶ $1"; "${PSQL[@]}" "${@:2}" -f "$1" | tee "$log/${1%.sql}.out"; }

# One file per migration module, parents before children (migration order).
MODULES=(
  40_module_programs_enrollment_invoicing.sql
  41_module_enrollment_fields.sql
  42_module_finance.sql
  43_module_bank_reconciliation.sql
  44_module_classrooms_content.sql
  45_module_attendance_assessment.sql
  46_module_collections.sql
  47_module_crm_email.sql
  48_module_certificates.sql
  49_module_activity_audit.sql
  50_module_invitations.sql
)

step 00_setup_fdw.sql -v old_host="$OLD_HOST" -v old_port="${OLD_PORT:-5432}" -v old_db=postgres -v old_user="$OLD_USER" -v old_pass="$OLD_PASS"
step 10_users.sql
step 20_hubs_memberships.sql
step 30_settings.sql -v futurelabs_email_from="$FUTURELABS_EMAIL_FROM"
step 35_resolve_hubs.sql   # stops if any old row has no hub

for m in "${MODULES[@]}"; do
  step "$m"
  step 50_validate.sql
  grep -q 'INVALID' "$log/50_validate.out" && { echo "✖ validation failed after $m"; exit 1; }
done

step 60_reconcile.sql
grep -q 'BLOCKED' "$log/60_reconcile.out" && { echo "✖ reconciliation failed — do not cut over"; exit 1; }

step 70_storage.sql -v old_url="$OLD_SUPABASE_URL" -v new_url="$NEW_SUPABASE_URL"
grep -q 'STORAGE BLOCKED' "$log/70_storage.out" && { echo "✖ storage mapping failed"; exit 1; }
"${PSQL[@]}" -c "\copy (select distinct bucket, old_path, new_path from move.storage_map order by 1, 2) to '$log/storage_map.csv' csv header"

if [ -n "${OLD_SERVICE_ROLE_KEY:-}" ] && [ -n "${NEW_SERVICE_ROLE_KEY:-}" ]; then
  node 71_copy_storage.mjs "$log/storage_map.csv" | tee "$log/71_copy_storage.out"
else
  echo "▶ storage objects not copied (no service keys): node 71_copy_storage.mjs $log/storage_map.csv"
fi
echo "✔ data move complete. After sign-off: 90_cleanup.sql. Logs in $log"
