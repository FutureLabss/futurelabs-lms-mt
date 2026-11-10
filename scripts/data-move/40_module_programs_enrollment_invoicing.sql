-- =============================================================================
-- 40_module_programs_enrollment_invoicing.sql — migration module 0002.
-- Tables: programs, organizations, organization_members, enrollments, invoices,
--         installments, payments, pending_payments, hub_counters
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Also: organization_members from old profiles, the NOT VALID amount check, invoice counters.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- programs
insert into public.programs (
  id, hub_id, program_name, description, active, created_at, updated_at)
select
  o.id, rh.hub_id, o.program_name, o.description, o.active, o.created_at, o.updated_at
from old_public.programs o
join move.row_hub rh on rh.tbl = 'programs' and rh.id = o.id;

-- organizations
insert into public.organizations (
  id, hub_id, organization_name, organization_type, contact_name, contact_email,
  active, created_at, updated_at)
select
  o.id, rh.hub_id, o.organization_name, o.organization_type, o.contact_name,
  o.contact_email, o.active, o.created_at, o.updated_at
from old_public.organizations o
join move.row_hub rh on rh.tbl = 'organizations' and rh.id = o.id;

-- organization_members: sponsors' old profiles.organization_id
insert into public.organization_members (hub_id, organization_id, user_id)
select rh.hub_id, p.organization_id, p.user_id
from old_public.profiles p
join move.row_hub rh on rh.tbl = 'organizations' and rh.id = p.organization_id
where p.organization_id is not null;

-- enrollments: cached total_amount / amount_paid copied as they are
insert into public.enrollments (
  id, hub_id, user_id, full_name, email, phone, program_id, cohort_id,
  organization_id, enrollment_status, total_amount, amount_paid, first_payment_date,
  last_payment_date, created_at, updated_at, payment_type, payment_evidence_url,
  verification_status, address, guardian_name, guardian_phone,
  profile_requirements_version, whatsapp_opt_in, whatsapp_opt_in_at,
  guardian_contact_opt_in, guardian_contact_opt_in_at)
select
  o.id, rh.hub_id, o.user_id, o.full_name, o.email, o.phone, o.program_id,
  o.cohort_id, o.organization_id, o.enrollment_status, o.total_amount, o.amount_paid,
  o.first_payment_date, o.last_payment_date, o.created_at, o.updated_at,
  o.payment_type, o.payment_evidence_url, o.verification_status, o.address,
  o.guardian_name, o.guardian_phone, o.profile_requirements_version,
  o.whatsapp_opt_in, o.whatsapp_opt_in_at, o.guardian_contact_opt_in,
  o.guardian_contact_opt_in_at
from old_public.enrollments o
join move.row_hub rh on rh.tbl = 'enrollments' and rh.id = o.id;

-- invoices
insert into public.invoices (
  id, hub_id, enrollment_id, invoice_number, total_amount, currency, status,
  payment_plan_type, created_at, updated_at)
select
  o.id, rh.hub_id, o.enrollment_id, o.invoice_number, o.total_amount,
  upper(o.currency), o.status, o.payment_plan_type, o.created_at, o.updated_at
from old_public.invoices o
join move.row_hub rh on rh.tbl = 'invoices' and rh.id = o.id;

-- installments: the old amount >= 1000 check was NOT VALID (rows below it exist);
-- a CHECK still applies in replica mode, so it comes off for the load and goes
-- back NOT VALID, exactly as in the old database (decision 3).
alter table public.installments drop constraint installments_amount_not_placeholder;
-- installments
insert into public.installments (
  id, hub_id, invoice_id, amount, due_date, status, paid_at, created_at,
  paid_at_actual, paid_at_source, bank_transaction_id, paid_by)
select
  o.id, rh.hub_id, o.invoice_id, o.amount, o.due_date, o.status, o.paid_at,
  o.created_at, o.paid_at_actual, o.paid_at_source, o.bank_transaction_id, o.paid_by
from old_public.installments o
join move.row_hub rh on rh.tbl = 'installments' and rh.id = o.id;
alter table public.installments
  add constraint installments_amount_not_placeholder check (amount >= 1000) not valid;

-- payments
insert into public.payments (
  id, hub_id, invoice_id, installment_id, amount, payment_reference, payment_method,
  notes, created_at, payment_date, paid_at_actual, paid_at_source,
  bank_transaction_id, paid_by)
select
  o.id, rh.hub_id, o.invoice_id, o.installment_id, o.amount, o.payment_reference,
  o.payment_method, o.notes, o.created_at, o.payment_date, o.paid_at_actual,
  o.paid_at_source, o.bank_transaction_id, o.paid_by
from old_public.payments o
join move.row_hub rh on rh.tbl = 'payments' and rh.id = o.id;

-- pending_payments
insert into public.pending_payments (
  id, hub_id, invoice_id, enrollment_id, installment_id, amount, payment_reference,
  evidence_url, notes, status, submitted_by, reviewed_by, reviewed_at, created_at,
  updated_at)
select
  o.id, rh.hub_id, o.invoice_id, o.enrollment_id, o.installment_id, o.amount,
  o.payment_reference, o.evidence_url, o.notes, o.status, o.submitted_by,
  o.reviewed_by, o.reviewed_at, o.created_at, o.updated_at
from old_public.pending_payments o
join move.row_hub rh on rh.tbl = 'pending_payments' and rh.id = o.id;

-- invoice counters continue from each hub's highest number (old: one global sequence)
insert into hub_counters (hub_id, name, last_value)
select hub_id, 'invoice',
       coalesce(max(nullif(regexp_replace(invoice_number, '\D', '', 'g'), '')::bigint), 0)
from public.invoices
group by hub_id
on conflict (hub_id, name) do update set last_value = excluded.last_value;

insert into move.loaded values ('programs'), ('organizations'), ('organization_members'), ('enrollments'), ('invoices'), ('installments'), ('payments'), ('pending_payments'), ('hub_counters');

select tbl, count(*) as rows from (
  select 'programs' as tbl from public.programs
  union all
  select 'organizations' as tbl from public.organizations
  union all
  select 'organization_members' as tbl from public.organization_members
  union all
  select 'enrollments' as tbl from public.enrollments
  union all
  select 'invoices' as tbl from public.invoices
  union all
  select 'installments' as tbl from public.installments
  union all
  select 'payments' as tbl from public.payments
  union all
  select 'pending_payments' as tbl from public.pending_payments
  union all
  select 'hub_counters' as tbl from public.hub_counters
) x group by tbl order by tbl;
commit;
