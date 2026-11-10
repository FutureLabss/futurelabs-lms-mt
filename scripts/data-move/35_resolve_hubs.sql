-- =============================================================================
-- 35_resolve_hubs.sql — decides, BEFORE anything tenant-scoped is loaded, which
-- hub every old row belongs to, and stops if any row has no answer.
--
-- The old schema left hub_id NULL on twenty tables and on every child table, and
-- filled the gaps at write time from the caller's hub (get_my_hub_id) or simply
-- FutureLabs. The move does not guess: a row takes its own hub_id, else its
-- parent's (as the new inherit_hub_id triggers would), else - only for per-person
-- rows (notifications, calendar tokens, audit entries, invites) - the hub of that
-- person's old hub_members row (unique per user in the old schema). Anything still
-- unresolved is listed and the move stops, for the owner to decide.
--
-- move.row_hub also carries classroom_id for the content/assessment children that
-- gained the column (tracks, modules, units, lessons, assignment_submissions,
-- presentation_grades). move.loaded tells 50_validate which tables are in.
-- =============================================================================
begin;

-- Refuse a target that already holds tenant data: the modules are plain INSERTs.
do $$
begin
  if exists (select 1 from programs) or exists (select 1 from enrollments)
     or exists (select 1 from invoices) or exists (select 1 from classrooms) then
    raise exception 'target already has tenant rows: reset it before moving data';
  end if;
end $$;

drop schema if exists move cascade;
create schema move;
revoke all on schema move from public, anon, authenticated;

create table move.row_hub (
  tbl          text not null,
  id           uuid not null,
  hub_id       uuid,
  classroom_id uuid,
  primary key (tbl, id)
);
create table move.user_hub (user_id uuid primary key, hub_id uuid not null);
create table move.loaded (tbl text primary key);
-- shared custom fields (old hub_id NULL) get one copy per hub
create table move.field_map (old_id uuid, hub_id uuid, new_id uuid not null, primary key (old_id, hub_id));

create function move.h(p_tbl text, p_id uuid) returns uuid
language sql stable as $$ select hub_id from move.row_hub where tbl = p_tbl and id = p_id $$;
create function move.c(p_tbl text, p_id uuid) returns uuid
language sql stable as $$ select classroom_id from move.row_hub where tbl = p_tbl and id = p_id $$;
create function move.u(p_user uuid) returns uuid
language sql stable as $$ select hub_id from move.user_hub where user_id = p_user $$;

-- tables 10-30 already loaded
insert into move.loaded values ('hubs'), ('hub_memberships'), ('hub_settings'),
  ('platform_admins'), ('profiles');

insert into move.user_hub select user_id, hub_id from old_public.hub_members;

-- ---------------------------------------------------------------------------
-- Rows in parent-before-child order. r(tbl, select) keeps each rule to one line.
-- ---------------------------------------------------------------------------
create function pg_temp.r(p_tbl text, p_sql text) returns void language plpgsql as $$
begin
  execute format('insert into move.row_hub (tbl, id, hub_id, classroom_id) select %L, x.id, x.hub_id, x.classroom_id from (%s) x(id, hub_id, classroom_id)', p_tbl, p_sql);
end $$;

-- programmes, organisations, staff, classrooms, cohorts
select pg_temp.r('programs',      'select id, hub_id, null::uuid classroom_id from old_public.programs');
select pg_temp.r('organizations', 'select id, hub_id, null::uuid classroom_id from old_public.organizations');
select pg_temp.r('staff',         'select id, coalesce(hub_id, move.h(''programs'', program_id)), null::uuid from old_public.staff');
select pg_temp.r('classrooms',    'select id, coalesce(hub_id, move.h(''programs'', program_id)), id from old_public.classrooms');
select pg_temp.r('cohorts',       'select id, coalesce(hub_id, move.h(''classrooms'', classroom_id), move.h(''programs'', program_id)), classroom_id from old_public.cohorts');

-- enrolment and invoicing (old enrollments had no hub_id: the programme's)
select pg_temp.r('enrollments',      'select id, coalesce(move.h(''programs'', program_id), move.h(''cohorts'', cohort_id), move.h(''organizations'', organization_id)), null::uuid from old_public.enrollments');
select pg_temp.r('invoices',         'select id, move.h(''enrollments'', enrollment_id), null::uuid from old_public.invoices');
select pg_temp.r('installments',     'select id, move.h(''invoices'', invoice_id), null::uuid from old_public.installments');
select pg_temp.r('payments',         'select id, coalesce(move.h(''invoices'', invoice_id), move.h(''installments'', installment_id)), null::uuid from old_public.payments');
select pg_temp.r('pending_payments', 'select id, coalesce(move.h(''invoices'', invoice_id), move.h(''enrollments'', enrollment_id)), null::uuid from old_public.pending_payments');

-- enrolment fields (shared fields stay NULL here; field_map copies them per hub)
select pg_temp.r('custom_fields', 'select id, hub_id, null::uuid from old_public.custom_fields');
select pg_temp.r('field_values',  'select id, move.h(''enrollments'', enrollment_id), null::uuid from old_public.field_values');

-- finance
select pg_temp.r('expenses',                'select id, hub_id, null::uuid from old_public.expenses');
select pg_temp.r('other_income',            'select id, hub_id, null::uuid from old_public.other_income');
select pg_temp.r('recurring_expenses',      'select id, hub_id, null::uuid from old_public.recurring_expenses');
select pg_temp.r('recurring_income',        'select id, hub_id, null::uuid from old_public.recurring_income');
select pg_temp.r('enrollment_targets',      'select id, hub_id, null::uuid from old_public.enrollment_targets');
select pg_temp.r('payroll_runs',            'select id, move.h(''staff'', staff_id), null::uuid from old_public.payroll_runs');
select pg_temp.r('staff_invoices',          'select id, coalesce(move.h(''staff'', staff_id), move.h(''expenses'', expense_id), move.u(submitted_by)), null::uuid from old_public.staff_invoices');
select pg_temp.r('invoice_change_requests', 'select id, move.h(''invoices'', invoice_id), null::uuid from old_public.invoice_change_requests');
select pg_temp.r('scholarships',            'select id, coalesce(hub_id, move.h(''enrollments'', enrollment_id)), null::uuid from old_public.scholarships');

-- bank ledger
select pg_temp.r('bank_transactions', 'select id, hub_id, null::uuid from old_public.bank_transactions');

-- classrooms and the content hierarchy (classroom_id carried down)
select pg_temp.r('classroom_staff',       'select id, move.h(''classrooms'', classroom_id), classroom_id from old_public.classroom_staff');
select pg_temp.r('classroom_students',    'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''enrollments'', enrollment_id)), classroom_id from old_public.classroom_students');
select pg_temp.r('classroom_permissions', 'select id, move.h(''classroom_staff'', classroom_staff_id), move.c(''classroom_staff'', classroom_staff_id) from old_public.classroom_permissions');
select pg_temp.r('cohort_students',       'select id, move.h(''cohorts'', cohort_id), null::uuid from old_public.cohort_students');
select pg_temp.r('curricula',             'select id, move.h(''classrooms'', classroom_id), classroom_id from old_public.curricula');
select pg_temp.r('tracks',                'select id, move.h(''curricula'', curriculum_id), move.c(''curricula'', curriculum_id) from old_public.tracks');
select pg_temp.r('modules',               'select id, move.h(''tracks'', track_id), move.c(''tracks'', track_id) from old_public.modules');
select pg_temp.r('units',                 'select id, move.h(''modules'', module_id), move.c(''modules'', module_id) from old_public.units');
select pg_temp.r('lessons',               'select id, move.h(''units'', unit_id), move.c(''units'', unit_id) from old_public.lessons');
select pg_temp.r('schedules',             'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''cohorts'', cohort_id)), classroom_id from old_public.schedules');

-- attendance and assessment
select pg_temp.r('attendance_sessions',    'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''cohorts'', cohort_id)), classroom_id from old_public.attendance_sessions');
select pg_temp.r('attendance_records',     'select id, coalesce(move.h(''attendance_sessions'', session_id), move.h(''classrooms'', classroom_id)), classroom_id from old_public.attendance_records');
select pg_temp.r('assignments',            'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''cohorts'', cohort_id)), classroom_id from old_public.assignments');
select pg_temp.r('assignment_submissions', 'select id, move.h(''assignments'', assignment_id), move.c(''assignments'', assignment_id) from old_public.assignment_submissions');
select pg_temp.r('assignment_resources',   'select id, move.h(''assignments'', assignment_id), null::uuid from old_public.assignment_resources');
select pg_temp.r('presentations',          'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''cohorts'', cohort_id)), classroom_id from old_public.presentations');
select pg_temp.r('presentation_grades',    'select id, move.h(''presentations'', presentation_id), move.c(''presentations'', presentation_id) from old_public.presentation_grades');
select pg_temp.r('student_risk_flags',     'select id, coalesce(hub_id, move.h(''cohorts'', cohort_id), move.h(''enrollments'', enrollment_id)), null::uuid from old_public.student_risk_flags');
select pg_temp.r('dropout_cases',          'select id, coalesce(hub_id, move.h(''cohorts'', cohort_id), move.h(''enrollments'', enrollment_id)), null::uuid from old_public.dropout_cases');

-- collections
select pg_temp.r('payment_followups',   'select id, coalesce(hub_id, move.h(''enrollments'', enrollment_id)), null::uuid from old_public.payment_followups');
select pg_temp.r('payment_escalations', 'select id, coalesce(hub_id, move.h(''installments'', installment_id), move.h(''enrollments'', enrollment_id)), null::uuid from old_public.payment_escalations');

-- CRM and email: hub_id was NOT NULL on every one of these
select pg_temp.r(t, format('select id, hub_id, null::uuid from old_public.%I', t))
from unnest(array['email_suppressions', 'lead_sources', 'lead_tags', 'lead_scoring_settings',
  'lead_scoring_rules', 'crm_leads', 'lead_activities', 'lead_follow_ups', 'lead_score_events',
  'lead_tag_assignments', 'marketing_email_templates', 'marketing_campaigns',
  'marketing_campaign_steps', 'marketing_campaign_enrollments', 'marketing_consent_history',
  'marketing_email_deliveries', 'email_contacts', 'email_digests', 'email_digest_deliveries',
  'onboarding_steps', 'onboarding_journeys', 'onboarding_deliveries']) t;

-- certificates
select pg_temp.r('certificates',         'select id, coalesce(hub_id, move.h(''enrollments'', enrollment_id)), null::uuid from old_public.certificates');
select pg_temp.r('certificate_requests', 'select id, coalesce(hub_id, move.h(''enrollments'', enrollment_id)), null::uuid from old_public.certificate_requests');

-- activity and audit
select pg_temp.r('notifications',           'select id, coalesce(hub_id, move.h(''enrollments'', enrollment_id), move.u(user_id)), null::uuid from old_public.notifications');
select pg_temp.r('activity_events',         'select id, coalesce(hub_id, move.h(''cohorts'', cohort_id), move.h(''classrooms'', classroom_id)), null::uuid from old_public.activity_events');
select pg_temp.r('activity_report_viewers', 'select id, hub_id, null::uuid from old_public.activity_report_viewers');
-- old tokens were one per user, keyed by user_id
select pg_temp.r('calendar_feed_tokens',    'select user_id as id, coalesce(hub_id, move.u(user_id)), null::uuid from old_public.calendar_feed_tokens');

-- invitations
select pg_temp.r('hub_invitations',       'select id, hub_id, null::uuid from old_public.hub_invitations');
select pg_temp.r('pending_admin_invites', 'select id, move.u(invited_by), null::uuid from old_public.pending_admin_invites');
select pg_temp.r('staff_invitations',     'select id, coalesce(move.h(''classrooms'', classroom_id), move.h(''staff'', staff_id)), classroom_id from old_public.staff_invitations');

-- audit entries: the logged entity's hub (any table above), a hub entity itself,
-- the details' hub_id, else the acting user's hub
select pg_temp.r('audit_logs', $q$
  select a.id,
         coalesce((select r.hub_id from move.row_hub r where r.id = a.entity_id and r.hub_id is not null limit 1),
                  (select h.id from old_public.hubs h where a.entity_type = 'hub' and h.id = a.entity_id),
                  case when a.details->>'hub_id' ~* '^[0-9a-f]{8}-([0-9a-f]{4}-){3}[0-9a-f]{12}$'
                       then (a.details->>'hub_id')::uuid end,
                  case when a.entity_type in ('user', 'auth') then move.u(a.entity_id) end,
                  move.u(a.user_id)),
         null::uuid
  from old_public.audit_logs a $q$);

-- shared custom fields: one copy per hub, with a stable new id per (field, hub)
insert into move.field_map (old_id, hub_id, new_id)
select f.id, h.id, md5(f.id::text || h.id::text)::uuid
from old_public.custom_fields f cross join old_public.hubs h
where f.hub_id is null;

-- ---------------------------------------------------------------------------
-- Stop here if any row has no hub, or points at a hub that does not exist.
-- ---------------------------------------------------------------------------
create temp table unresolved as
select tbl, count(*) as rows_without_hub
from move.row_hub
where hub_id is null and not (tbl = 'custom_fields')
group by tbl
union all
select tbl || ' (unknown hub)', count(*)
from move.row_hub r
where r.hub_id is not null and not exists (select 1 from hubs h where h.id = r.hub_id)
group by tbl;

select * from unresolved order by tbl;

-- Values the new CHECK constraints would refuse (replica mode does not skip CHECKs)
select 'invoices.currency' as what, currency as value, count(*) from old_public.invoices
where currency !~ '^[A-Z]{3}$' group by currency
union all
select 'hub_invitations.hub_role (pending, not demo)', hub_role, count(*) from old_public.hub_invitations
where hub_role not in ('owner','admin','manager','staff','marketing','student','sponsor')
  and accepted_at is null and not is_demo group by hub_role;

do $$
declare msg text;
begin
  select string_agg(tbl || ': ' || rows_without_hub, ', ' order by tbl) into msg from unresolved;
  if msg is not null then
    raise exception 'rows with no hub (decide where they belong before moving): %', msg;
  end if;
end $$;

select tbl, count(*) as rows, count(distinct hub_id) as hubs
from move.row_hub group by tbl order by tbl;
commit;
