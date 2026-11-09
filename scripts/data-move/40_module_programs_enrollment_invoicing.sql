-- =============================================================================
-- 40_module_programs_enrollment_invoicing.sql — tenant data, one transaction
-- per module, parents before children, triggers OFF.
--
-- session_replication_role = replica stops trg_activity_* from sending thousands
-- of notifications and stops hub triggers running without a request. It ALSO
-- skips FK checks, so this script fills hub_id on every row itself:
--   roots    -> the source row's hub_id
--   children -> their parent's hub_id (joined from the OLD parent)
-- 50_validate.sql then re-checks every FK with triggers back on.
--
-- Copy this file per module (port-plan order) and extend the column lists from
-- reference/baseline_raw.sql. Column lists here match migration 0002.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- roots -----------------------------------------------------------------------
insert into programs (id, hub_id, name, slug, fee_amount, is_active, created_at)
select id, hub_id, name, slug, fee_amount, is_active, created_at
from old_public.programs;

insert into organizations (id, hub_id, name, created_at)
select id, hub_id, name, created_at
from old_public.organizations;

insert into enrollments (id, hub_id, program_id, organization_id, student_user_id,
                         full_name, email, phone, phone_normalized, status, created_at)
select id, hub_id, program_id, organization_id, student_user_id,
       full_name, email, phone, phone_normalized, status, created_at
from old_public.enrollments;

insert into invoices (id, hub_id, enrollment_id, invoice_number, total_amount,
                      amount_paid, status, issued_at, created_at)
select id, hub_id, enrollment_id, invoice_number, total_amount,
       amount_paid, status, issued_at, created_at
from old_public.invoices;

-- children: hub_id from the parent ----------------------------------------------
insert into installments (id, hub_id, invoice_id, due_date, amount, paid_at)
select c.id, p.hub_id, c.invoice_id, c.due_date, c.amount, c.paid_at
from old_public.installments c
join old_public.invoices p on p.id = c.invoice_id;

insert into payments (id, hub_id, invoice_id, amount, reference, method, paid_at)
select c.id, p.hub_id, c.invoice_id, c.amount, c.reference, c.method, c.paid_at
from old_public.payments c
join old_public.invoices p on p.id = c.invoice_id;

-- rows the inner joins dropped (orphans in the old DB) — must be zero or explained
select 'installments' as tbl, count(*) as orphans
from old_public.installments c
where not exists (select 1 from old_public.invoices p where p.id = c.invoice_id)
union all
select 'payments', count(*)
from old_public.payments c
where not exists (select 1 from old_public.invoices p where p.id = c.invoice_id);

commit;
