-- =============================================================================
-- 42_module_finance.sql — migration module 0005.
-- Tables: staff, expenses, other_income, payroll_runs, recurring_expenses,
--         recurring_income, staff_invoices, invoice_change_requests, scholarships,
--         enrollment_targets
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old and new column lists match apart from hub_id.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- staff
insert into public.staff (
  id, hub_id, full_name, role_title, base_salary, email, phone, active, created_at,
  updated_at, bank_name, account_number, program_id, externally_funded, funder_name)
select
  o.id, rh.hub_id, o.full_name, o.role_title, o.base_salary, o.email, o.phone,
  o.active, o.created_at, o.updated_at, o.bank_name, o.account_number, o.program_id,
  o.externally_funded, o.funder_name
from old_public.staff o
join move.row_hub rh on rh.tbl = 'staff' and rh.id = o.id;

-- expenses
insert into public.expenses (
  id, hub_id, category, vendor_name, amount, payment_date, payment_method,
  payment_reference, notes, recorded_by, created_at, updated_at)
select
  o.id, rh.hub_id, o.category, o.vendor_name, o.amount, o.payment_date,
  o.payment_method, o.payment_reference, o.notes, o.recorded_by, o.created_at,
  o.updated_at
from old_public.expenses o
join move.row_hub rh on rh.tbl = 'expenses' and rh.id = o.id;

-- other_income
insert into public.other_income (
  id, hub_id, category, payer_name, amount, payment_date, payment_method,
  payment_reference, notes, recorded_by, created_at, updated_at)
select
  o.id, rh.hub_id, o.category, o.payer_name, o.amount, o.payment_date,
  o.payment_method, o.payment_reference, o.notes, o.recorded_by, o.created_at,
  o.updated_at
from old_public.other_income o
join move.row_hub rh on rh.tbl = 'other_income' and rh.id = o.id;

-- payroll_runs
insert into public.payroll_runs (
  id, hub_id, staff_id, pay_month, amount, status, paid_at, notes, created_at,
  updated_at)
select
  o.id, rh.hub_id, o.staff_id, o.pay_month, o.amount, o.status, o.paid_at, o.notes,
  o.created_at, o.updated_at
from old_public.payroll_runs o
join move.row_hub rh on rh.tbl = 'payroll_runs' and rh.id = o.id;

-- recurring_expenses
insert into public.recurring_expenses (
  id, hub_id, category, vendor_name, amount, frequency, start_date, end_date,
  next_due_date, last_posted_date, payment_method, notes, active, created_by,
  created_at, updated_at)
select
  o.id, rh.hub_id, o.category, o.vendor_name, o.amount, o.frequency, o.start_date,
  o.end_date, o.next_due_date, o.last_posted_date, o.payment_method, o.notes,
  o.active, o.created_by, o.created_at, o.updated_at
from old_public.recurring_expenses o
join move.row_hub rh on rh.tbl = 'recurring_expenses' and rh.id = o.id;

-- recurring_income
insert into public.recurring_income (
  id, hub_id, category, payer_name, amount, frequency, start_date, end_date,
  next_due_date, last_posted_date, payment_method, notes, active, created_by,
  created_at, updated_at, payer_email, payer_phone, reminder_3d_sent_at,
  reminder_1d_sent_at, overdue_sent_at)
select
  o.id, rh.hub_id, o.category, o.payer_name, o.amount, o.frequency, o.start_date,
  o.end_date, o.next_due_date, o.last_posted_date, o.payment_method, o.notes,
  o.active, o.created_by, o.created_at, o.updated_at, o.payer_email, o.payer_phone,
  o.reminder_3d_sent_at, o.reminder_1d_sent_at, o.overdue_sent_at
from old_public.recurring_income o
join move.row_hub rh on rh.tbl = 'recurring_income' and rh.id = o.id;

-- staff_invoices
insert into public.staff_invoices (
  id, hub_id, staff_id, submitted_by, staff_name, title, description, amount,
  evidence_url, status, reviewed_by, reviewed_at, rejection_reason, expense_id,
  created_at, updated_at)
select
  o.id, rh.hub_id, o.staff_id, o.submitted_by, o.staff_name, o.title, o.description,
  o.amount, o.evidence_url, o.status, o.reviewed_by, o.reviewed_at,
  o.rejection_reason, o.expense_id, o.created_at, o.updated_at
from old_public.staff_invoices o
join move.row_hub rh on rh.tbl = 'staff_invoices' and rh.id = o.id;

-- invoice_change_requests
insert into public.invoice_change_requests (
  id, hub_id, invoice_id, action, payload, status, requested_by, reviewed_by,
  reviewed_at, reason, created_at, updated_at)
select
  o.id, rh.hub_id, o.invoice_id, o.action, o.payload, o.status, o.requested_by,
  o.reviewed_by, o.reviewed_at, o.reason, o.created_at, o.updated_at
from old_public.invoice_change_requests o
join move.row_hub rh on rh.tbl = 'invoice_change_requests' and rh.id = o.id;

-- scholarships
insert into public.scholarships (
  id, hub_id, enrollment_id, amount, applied_amount, funded_by, reason, awarded_by,
  awarded_at, revoked_by, revoked_at, revoke_reason)
select
  o.id, rh.hub_id, o.enrollment_id, o.amount, o.applied_amount, o.funded_by, o.reason,
  o.awarded_by, o.awarded_at, o.revoked_by, o.revoked_at, o.revoke_reason
from old_public.scholarships o
join move.row_hub rh on rh.tbl = 'scholarships' and rh.id = o.id;

-- enrollment_targets
insert into public.enrollment_targets (
  id, hub_id, target_month, target_count, notes, created_by, created_at, updated_at)
select
  o.id, rh.hub_id, o.target_month, o.target_count, o.notes, o.created_by,
  o.created_at, o.updated_at
from old_public.enrollment_targets o
join move.row_hub rh on rh.tbl = 'enrollment_targets' and rh.id = o.id;

insert into move.loaded values ('staff'), ('expenses'), ('other_income'), ('payroll_runs'), ('recurring_expenses'), ('recurring_income'), ('staff_invoices'), ('invoice_change_requests'), ('scholarships'), ('enrollment_targets');

select tbl, count(*) as rows from (
  select 'staff' as tbl from public.staff
  union all
  select 'expenses' as tbl from public.expenses
  union all
  select 'other_income' as tbl from public.other_income
  union all
  select 'payroll_runs' as tbl from public.payroll_runs
  union all
  select 'recurring_expenses' as tbl from public.recurring_expenses
  union all
  select 'recurring_income' as tbl from public.recurring_income
  union all
  select 'staff_invoices' as tbl from public.staff_invoices
  union all
  select 'invoice_change_requests' as tbl from public.invoice_change_requests
  union all
  select 'scholarships' as tbl from public.scholarships
  union all
  select 'enrollment_targets' as tbl from public.enrollment_targets
) x group by tbl order by tbl;
commit;
