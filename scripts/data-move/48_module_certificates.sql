-- =============================================================================
-- 48_module_certificates.sql — migration module 0011.
-- Tables: certificates, certificate_requests
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old and new column lists match apart from hub_id.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- certificates
insert into public.certificates (
  id, hub_id, enrollment_id, cohort_id, student_id, code, student_name, program_name,
  cohort_label, completed_on, issued_at, issued_by, issued_by_name, emailed_at,
  revoked_at, revoked_by, revoke_reason, request_id, fee_override_reason)
select
  o.id, rh.hub_id, o.enrollment_id, o.cohort_id, o.student_id, o.code, o.student_name,
  o.program_name, o.cohort_label, o.completed_on, o.issued_at, o.issued_by,
  o.issued_by_name, o.emailed_at, o.revoked_at, o.revoked_by, o.revoke_reason,
  o.request_id, o.fee_override_reason
from old_public.certificates o
join move.row_hub rh on rh.tbl = 'certificates' and rh.id = o.id;

-- certificate_requests
insert into public.certificate_requests (
  id, hub_id, enrollment_id, student_name, note, status, requested_by, requested_at,
  decided_by, decided_at, decision_note, certificate_id)
select
  o.id, rh.hub_id, o.enrollment_id, o.student_name, o.note, o.status, o.requested_by,
  o.requested_at, o.decided_by, o.decided_at, o.decision_note, o.certificate_id
from old_public.certificate_requests o
join move.row_hub rh on rh.tbl = 'certificate_requests' and rh.id = o.id;

insert into move.loaded values ('certificates'), ('certificate_requests');

select tbl, count(*) as rows from (
  select 'certificates' as tbl from public.certificates
  union all
  select 'certificate_requests' as tbl from public.certificate_requests
) x group by tbl order by tbl;
commit;
