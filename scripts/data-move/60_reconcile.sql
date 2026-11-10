-- =============================================================================
-- 60_reconcile.sql — per hub, old vs new, after every module has loaded.
-- ANY difference blocks cut-over.
--   1. row counts per table per hub (the old side attributed by move.row_hub)
--   2. money per hub: enrolment cached totals, paid installments, payments
--   3. the finance summary per hub per month, old logic vs new get_finance_summary
-- Read-only on public; works in temp tables and the move schema.
-- =============================================================================
-- Both sides bucket months with date_trunc on timestamptz, which follows the
-- session time zone: pin it to UTC, as the old production database ran.
set timezone = 'UTC';

-- ---------------------------------------------------------------------------
-- 1. Row counts
-- ---------------------------------------------------------------------------
create temp table r_expected (tbl text, hub_id uuid, n bigint);

-- every old row the resolver placed, except the ones the modules leave out
insert into r_expected
select r.tbl, r.hub_id, count(*)
from move.row_hub r
where not (r.tbl = 'custom_fields' and r.hub_id is null)
  and not (r.tbl = 'hub_invitations' and exists (
        select 1 from old_public.hub_invitations i
        where i.id = r.id
          and (i.is_demo or i.hub_role not in ('owner','admin','manager','staff','marketing','student','sponsor'))))
group by r.tbl, r.hub_id;

-- shared custom fields: one copy per hub
insert into r_expected select 'custom_fields', hub_id, count(*) from move.field_map group by hub_id;
-- tables keyed by hub_id in the old schema, and rows built from other tables
insert into r_expected select 'email_digest_settings', hub_id, count(*) from old_public.email_digest_settings group by hub_id;
insert into r_expected select 'onboarding_settings', hub_id, count(*) from old_public.onboarding_settings group by hub_id;
insert into r_expected
select 'organization_members', move.h('organizations', p.organization_id), count(*)
from old_public.profiles p where p.organization_id is not null group by 2;
insert into r_expected
select 'bank_accounts', hub_id, count(distinct account_number)
from (select move.h('bank_transactions', id) hub_id, account_number from old_public.bank_transactions) b
group by hub_id;

create temp table r_counts (tbl text, hub_id uuid, old_n bigint, new_n bigint);
do $$
declare t text;
begin
  for t in select distinct tbl from r_expected loop
    execute format($q$
      insert into r_counts
      select %1$L, coalesce(o.hub_id, n.hub_id), coalesce(o.n, 0), coalesce(n.n, 0)
      from (select hub_id, sum(n) n from r_expected where tbl = %1$L group by hub_id) o
      full join (select hub_id, count(*) n from public.%1$I group by hub_id) n using (hub_id)
    $q$, t);
  end loop;
end $$;

select c.tbl, h.slug, c.old_n, c.new_n
from r_counts c left join hubs h on h.id = c.hub_id
where c.old_n <> c.new_n order by c.tbl, h.slug;

-- ---------------------------------------------------------------------------
-- 2. Money per hub. Enrolment totals are the cached columns every page reads
--    (CLAUDE.md); paid installments and payments are what revenue is built from.
-- ---------------------------------------------------------------------------
create temp table r_money (slug text, what text, old_v numeric, new_v numeric);

insert into r_money
with o as (
  select move.h('enrollments', e.id) hub_id,
         sum(e.total_amount) total, sum(e.amount_paid) paid
  from old_public.enrollments e group by 1),
n as (
  select hub_id, sum(total_amount) total, sum(amount_paid) paid from enrollments group by 1)
select h.slug, x.what, x.old_v, x.new_v
from hubs h
left join o on o.hub_id = h.id
left join n on n.hub_id = h.id
cross join lateral (values ('enrollments.total_amount', o.total, n.total),
                           ('enrollments.amount_paid',  o.paid,  n.paid)) x(what, old_v, new_v);

insert into r_money
select h.slug, 'installments paid',
       (select sum(i.amount) from old_public.installments i
        where i.status = 'paid' and move.h('installments', i.id) = h.id),
       (select sum(amount) from installments where status = 'paid' and hub_id = h.id)
from hubs h;

insert into r_money
select h.slug, 'payments',
       (select sum(p.amount) from old_public.payments p where move.h('payments', p.id) = h.id),
       (select sum(amount) from payments where hub_id = h.id)
from hubs h;

select * from r_money where old_v is distinct from new_v order by slug, what;

-- ---------------------------------------------------------------------------
-- 3. Finance summary per hub per month.
--    Old side: the old get_finance_summary body, run over old_public with the hub
--    passed in (the old function read it from get_my_hub_id()) - every leg and
--    filter as it was, hub via programs as it was.
--    New side: the new get_finance_summary, called once per hub with that hub in
--    x-hub-id and a platform admin as the caller.
--    Window: the first month any finance row exists, to the current month.
-- ---------------------------------------------------------------------------
create or replace function move.old_finance_summary(_hub uuid, _start date, _end date)
returns table (month date, revenue numeric, revenue_cash numeric, other_income_total numeric,
               payroll_total numeric, expenses_total numeric, profit numeric)
language sql stable as $$
  with bounds as (select (_end + interval '1 month')::date as _cut),
  months as (
    select generate_series(_start, _end, '1 month'::interval)::date as m
  ),
  rev as (
    select date_trunc('month', paid_at)::date as m, sum(amount) as total
    from (
      select p.payment_date::timestamptz as paid_at, p.amount
      from old_public.payments p
      join old_public.invoices i on i.id = p.invoice_id
      join old_public.enrollments e on e.id = i.enrollment_id
      join old_public.programs pr on pr.id = e.program_id, bounds
      where pr.hub_id = _hub
        and i.status != 'cancelled'
        and p.payment_date >= _start and p.payment_date < _cut
      union all
      select inst.due_date::timestamptz as paid_at, inst.amount
      from old_public.installments inst
      join old_public.invoices i on i.id = inst.invoice_id
      join old_public.enrollments e on e.id = i.enrollment_id
      join old_public.programs pr on pr.id = e.program_id, bounds
      where pr.hub_id = _hub
        and inst.status = 'paid'
        and i.status != 'cancelled'
        and inst.due_date >= _start and inst.due_date < _cut
    ) src
    group by 1
  ),
  rev_cash as (
    select date_trunc('month', paid_at)::date as m, sum(amount) as total
    from (
      select coalesce(p.paid_at_actual, p.payment_date::timestamptz) as paid_at, p.amount
      from old_public.payments p
      join old_public.invoices i on i.id = p.invoice_id
      join old_public.enrollments e on e.id = i.enrollment_id
      join old_public.programs pr on pr.id = e.program_id, bounds
      where pr.hub_id = _hub
        and i.status != 'cancelled'
        and coalesce(p.paid_at_actual, p.payment_date::timestamptz) >= _start
        and coalesce(p.paid_at_actual, p.payment_date::timestamptz) <  _cut
      union all
      select coalesce(inst.paid_at_actual, inst.paid_at) as paid_at, inst.amount
      from old_public.installments inst
      join old_public.invoices i on i.id = inst.invoice_id
      join old_public.enrollments e on e.id = i.enrollment_id
      join old_public.programs pr on pr.id = e.program_id, bounds
      where pr.hub_id = _hub
        and inst.status = 'paid'
        and i.status != 'cancelled'
        and coalesce(inst.paid_at_actual, inst.paid_at) >= _start
        and coalesce(inst.paid_at_actual, inst.paid_at) <  _cut
    ) src
    group by 1
  ),
  oi as (
    select date_trunc('month', o.payment_date)::date as m, coalesce(sum(o.amount), 0) as total
    from old_public.other_income o, bounds
    where o.hub_id = _hub and o.payment_date >= _start and o.payment_date < _cut
    group by 1
  ),
  pr as (
    select p.pay_month as m, coalesce(sum(p.amount), 0) as total
    from old_public.payroll_runs p
    join old_public.staff s on s.id = p.staff_id
    where s.hub_id = _hub and p.status = 'paid'
      and p.pay_month >= _start and p.pay_month <= _end
    group by 1
  ),
  ex as (
    select date_trunc('month', e.payment_date)::date as m, coalesce(sum(e.amount), 0) as total
    from old_public.expenses e, bounds
    where e.hub_id = _hub and e.payment_date >= _start and e.payment_date < _cut
    group by 1
  )
  select months.m,
         coalesce(rev.total, 0), coalesce(rev_cash.total, 0), coalesce(oi.total, 0),
         coalesce(pr.total, 0), coalesce(ex.total, 0),
         (coalesce(rev.total, 0) + coalesce(oi.total, 0)) - coalesce(pr.total, 0) - coalesce(ex.total, 0)
  from months
  left join rev      on rev.m      = months.m
  left join rev_cash on rev_cash.m = months.m
  left join oi       on oi.m       = months.m
  left join pr       on pr.m       = months.m
  left join ex       on ex.m       = months.m
$$;

create temp table r_window as
select date_trunc('month', least(
         (select min(payment_date) from old_public.payments),
         (select min(due_date) from old_public.installments),
         (select min(coalesce(paid_at_actual, paid_at))::date from old_public.installments),
         (select min(paid_at_actual)::date from old_public.payments),
         (select min(payment_date) from old_public.other_income),
         (select min(payment_date) from old_public.expenses),
         (select min(pay_month) from old_public.payroll_runs),
         current_date))::date as start_month,
       date_trunc('month', current_date)::date as end_month;
select * from r_window;

create temp table r_fin_old as
select h.id as hub_id, s.*
from hubs h, r_window w, lateral move.old_finance_summary(h.id, w.start_month, w.end_month) s;

create temp table r_fin_new (like r_fin_old);
create temp table r_fin_skipped (slug text, reason text);
do $$
declare
  h record;
  w record;
  _caller uuid := (select user_id from platform_admins order by granted_at limit 1);
begin
  if _caller is null then
    raise exception 'no platform admin to run get_finance_summary as (20_hubs_memberships makes them)';
  end if;
  select * into w from r_window;
  for h in select id, slug, status from hubs order by slug loop
    if h.status = 'suspended' then
      -- current_hub_id() refuses a suspended hub, so the new function cannot run for it
      insert into r_fin_skipped values (h.slug, 'suspended');
      continue;
    end if;
    perform set_config('request.headers', json_build_object('x-hub-id', h.id)::text, true);
    perform set_config('request.jwt.claims',
                       json_build_object('sub', _caller, 'role', 'authenticated')::text, true);
    insert into r_fin_new
    select h.id, s.* from get_finance_summary(null, w.start_month, w.end_month) s;
  end loop;
  perform set_config('request.headers', '', true);
  perform set_config('request.jwt.claims', '', true);
end $$;

create temp table r_fin_diff as
select h.slug, coalesce(o.month, n.month) as month,
       o.revenue as old_revenue,                       n.revenue as new_revenue,
       o.revenue_cash as old_revenue_cash,             n.revenue_cash as new_revenue_cash,
       o.other_income_total as old_other_income,       n.other_income_total as new_other_income,
       o.payroll_total as old_payroll,                 n.payroll_total as new_payroll,
       o.expenses_total as old_expenses,               n.expenses_total as new_expenses,
       o.profit as old_profit,                         n.profit as new_profit
from r_fin_old o
full join r_fin_new n on n.hub_id = o.hub_id and n.month = o.month
join hubs h on h.id = coalesce(o.hub_id, n.hub_id)
where not exists (select 1 from r_fin_skipped s where s.slug = h.slug)
  and (o.month is null or n.month is null
       or (o.revenue, o.revenue_cash, o.other_income_total, o.payroll_total, o.expenses_total, o.profit)
          is distinct from
          (n.revenue, n.revenue_cash, n.other_income_total, n.payroll_total, n.expenses_total, n.profit));

select * from r_fin_diff order by slug, month;
select * from r_fin_skipped;

-- Why payroll can differ: old staff rows with hub_id NULL were invisible to the old
-- summary (it filtered on staff.hub_id = the caller's hub), while 35_resolve_hubs
-- places them in their programme's hub, so the new summary counts their payroll.
-- Each one is a call for the owner: the money was paid, but the old dashboard never
-- showed it. (A NULL hub on expenses / other_income cannot get here: 35 stops.)
select h.slug, s.id as staff_id, s.full_name,
       (select sum(p.amount) from old_public.payroll_runs p
        where p.staff_id = s.id and p.status = 'paid') as paid_payroll_old_summary_missed
from old_public.staff s join hubs h on h.id = move.h('staff', s.id)
where s.hub_id is null
order by 1, 3;

-- The months themselves, per hub, for the record (cash basis is the dashboard default)
select h.slug, n.month, n.revenue_cash, n.revenue, n.other_income_total, n.payroll_total,
       n.expenses_total, n.profit
from r_fin_new n join hubs h on h.id = n.hub_id
where n.revenue <> 0 or n.revenue_cash <> 0 or n.other_income_total <> 0
   or n.payroll_total <> 0 or n.expenses_total <> 0
order by h.slug, n.month;

-- Verdict
select case
  when exists (select 1 from r_counts where old_n <> new_n)                then 'BLOCKED: row counts differ'
  when exists (select 1 from r_money where old_v is distinct from new_v)   then 'BLOCKED: money totals differ'
  when exists (select 1 from r_fin_diff)                                   then 'BLOCKED: monthly finance summary differs'
  when exists (select 1 from r_fin_skipped)                                then 'CHECK: counts, money and finance match; suspended hubs were not summarised (listed above)'
  else 'RECONCILED: counts, money and every monthly finance summary match'
end as verdict;
