-- =============================================================================
-- 60_reconcile.sql — per hub, old vs new. ANY difference blocks cut-over.
--   1. row counts per tenant table per hub
--   2. sum(amount_paid) and open balance per hub
--   3. finance summary per month of 2026 (fill in get_finance_summary's args)
-- Children are attributed to a hub through their parent on the OLD side.
-- =============================================================================

-- 1. Row counts (tables that exist on both sides with hub_id on the old side)
create temp table if not exists r_counts (tbl text, hub_id uuid, old_n bigint, new_n bigint);
truncate r_counts;
do $$
declare r record;
begin
  for r in
    select c.relname from pg_class c
    join pg_namespace s on s.oid = c.relnamespace and s.nspname = 'public'
    join pg_attribute a on a.attrelid = c.oid and a.attname = 'hub_id'
    where c.relkind = 'r'
      and exists (select 1 from pg_attribute o
                  join pg_class oc on oc.oid = o.attrelid
                  join pg_namespace os on os.oid = oc.relnamespace and os.nspname = 'old_public'
                  where oc.relname = c.relname and o.attname = 'hub_id')
  loop
    execute format($q$
      insert into r_counts
      select %1$L, coalesce(o.hub_id, n.hub_id), coalesce(o.n, 0), coalesce(n.n, 0)
      from (select hub_id, count(*) n from old_public.%1$I group by hub_id) o
      full join (select hub_id, count(*) n from public.%1$I group by hub_id) n using (hub_id)
    $q$, r.relname);
  end loop;
end $$;

-- children have no hub_id on the old side: compare totals
insert into r_counts
select 'installments', null::uuid, (select count(*) from old_public.installments), (select count(*) from installments)
union all
select 'payments', null::uuid, (select count(*) from old_public.payments), (select count(*) from payments);

select * from r_counts where old_n <> new_n order by tbl, hub_id;

-- 2. Money per hub
create temp table if not exists r_money as select null::text slug, 0::numeric old_paid,
  0::numeric new_paid, 0::numeric old_open, 0::numeric new_open, false differs limit 0;
truncate r_money;
insert into r_money
with old_m as (
  select hub_id, sum(amount_paid) paid, sum(total_amount - amount_paid) open_balance
  from old_public.invoices group by hub_id),
new_m as (
  select hub_id, sum(amount_paid) paid, sum(total_amount - amount_paid) open_balance
  from invoices group by hub_id)
select h.slug, o.paid, n.paid, o.open_balance, n.open_balance,
       (o.paid is distinct from n.paid or o.open_balance is distinct from n.open_balance)
from hubs h
left join old_m o on o.hub_id = h.id
left join new_m n on n.hub_id = h.id;
select * from r_money order by slug;

-- 3. Finance summary, every month of 2026, per hub.
--    get_finance_summary is ported with the finance module; its old signature is
--    in reference/baseline_raw.sql. Run the old one on the OLD project and the new
--    one here (with x-hub-id set per hub), export both to CSV and diff:
--
--    select set_config('request.headers', json_build_object('x-hub-id', '<hub>')::text, false);
--    select m::date as month, s.*
--    from generate_series('2026-01-01'::date, '2026-12-01', '1 month') m,
--         lateral get_finance_summary(/* start */ m::date, /* end */ (m + interval '1 month - 1 day')::date) s;

-- Verdict for steps 1–2
select case
  when exists (select 1 from r_counts where old_n <> new_n) then 'BLOCKED: row counts differ'
  when exists (select 1 from r_money where differs)        then 'BLOCKED: money totals differ'
  else 'Counts and totals match — now diff the monthly finance summaries (step 3)'
end as verdict;
