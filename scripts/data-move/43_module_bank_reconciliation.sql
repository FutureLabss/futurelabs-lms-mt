-- =============================================================================
-- 43_module_bank_reconciliation.sql — migration module 0006.
-- Tables: bank_accounts, bank_transactions
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- bank_accounts is new: built from the accounts the old ledger already holds.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- bank_accounts: one per (hub, account number) the old ledger holds. Name and
-- format are left for the owner (/platform/hubs); the importer needs neither.
insert into public.bank_accounts (hub_id, account_number)
select distinct rh.hub_id, o.account_number
from old_public.bank_transactions o
join move.row_hub rh on rh.tbl = 'bank_transactions' and rh.id = o.id;

-- bank_transactions
insert into public.bank_transactions (
  id, hub_id, account_number, occurred_at, amount, balance_after, transaction_ref,
  narration, payer, kind, statement_source, imported_at)
select
  o.id, rh.hub_id, o.account_number, o.occurred_at, o.amount, o.balance_after,
  o.transaction_ref, o.narration, o.payer, o.kind, o.statement_source, o.imported_at
from old_public.bank_transactions o
join move.row_hub rh on rh.tbl = 'bank_transactions' and rh.id = o.id;

insert into move.loaded values ('bank_accounts'), ('bank_transactions');

select tbl, count(*) as rows from (
  select 'bank_accounts' as tbl from public.bank_accounts
  union all
  select 'bank_transactions' as tbl from public.bank_transactions
) x group by tbl order by tbl;
commit;
