-- =============================================================================
-- 46_module_collections.sql — migration module 0009.
-- Tables: payment_followups, payment_escalations
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old and new column lists match apart from hub_id.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- payment_followups
insert into public.payment_followups (
  id, hub_id, enrollment_id, kind, note, promised_amount, promised_date, created_by,
  created_at)
select
  o.id, rh.hub_id, o.enrollment_id, o.kind, o.note, o.promised_amount,
  o.promised_date, o.created_by, o.created_at
from old_public.payment_followups o
join move.row_hub rh on rh.tbl = 'payment_followups' and rh.id = o.id;

-- payment_escalations
insert into public.payment_escalations (
  id, hub_id, enrollment_id, installment_id, stage_day, sent_at)
select
  o.id, rh.hub_id, o.enrollment_id, o.installment_id, o.stage_day, o.sent_at
from old_public.payment_escalations o
join move.row_hub rh on rh.tbl = 'payment_escalations' and rh.id = o.id;

insert into move.loaded values ('payment_followups'), ('payment_escalations');

select tbl, count(*) as rows from (
  select 'payment_followups' as tbl from public.payment_followups
  union all
  select 'payment_escalations' as tbl from public.payment_escalations
) x group by tbl order by tbl;
commit;
