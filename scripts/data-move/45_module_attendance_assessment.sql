-- =============================================================================
-- 45_module_attendance_assessment.sql — migration module 0008.
-- Tables: attendance_sessions, attendance_records, assignments,
--         assignment_submissions, assignment_resources, presentations,
--         presentation_grades, student_risk_flags, dropout_cases
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- assignment_submissions / presentation_grades gain classroom_id: their parent's.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- attendance_sessions
insert into public.attendance_sessions (
  id, hub_id, classroom_id, cohort_id, lesson_id, code, code_expires_at,
  duration_mins, status, generated_by, created_at, closed_at, schedule_id,
  late_after_mins)
select
  o.id, rh.hub_id, o.classroom_id, o.cohort_id, o.lesson_id, o.code,
  o.code_expires_at, o.duration_mins, o.status, o.generated_by, o.created_at,
  o.closed_at, o.schedule_id, o.late_after_mins
from old_public.attendance_sessions o
join move.row_hub rh on rh.tbl = 'attendance_sessions' and rh.id = o.id;

-- attendance_records
insert into public.attendance_records (
  id, hub_id, session_id, lesson_id, classroom_id, cohort_id, student_id,
  enrollment_id, attendance_status, method, student_lat, student_lng, distance_metres,
  geofence_passed, marked_at, schedule_id)
select
  o.id, rh.hub_id, o.session_id, o.lesson_id, o.classroom_id, o.cohort_id,
  o.student_id, o.enrollment_id, o.attendance_status, o.method, o.student_lat,
  o.student_lng, o.distance_metres, o.geofence_passed, o.marked_at, o.schedule_id
from old_public.attendance_records o
join move.row_hub rh on rh.tbl = 'attendance_records' and rh.id = o.id;

-- assignments
insert into public.assignments (
  id, hub_id, classroom_id, cohort_id, lesson_id, curriculum_lesson_id, title,
  instructions, due_date, status, created_by, created_at, updated_at, unit_id,
  max_score, pass_score)
select
  o.id, rh.hub_id, o.classroom_id, o.cohort_id, o.lesson_id, o.curriculum_lesson_id,
  o.title, o.instructions, o.due_date, o.status, o.created_by, o.created_at,
  o.updated_at, o.unit_id, o.max_score, o.pass_score
from old_public.assignments o
join move.row_hub rh on rh.tbl = 'assignments' and rh.id = o.id;

-- assignment_submissions
insert into public.assignment_submissions (
  id, hub_id, classroom_id, assignment_id, student_id, enrollment_id, submission_text,
  file_url, submitted_at, status, grade, feedback, graded_by, graded_at, created_at,
  image_url, link_url, score)
select
  o.id, rh.hub_id, rh.classroom_id, o.assignment_id, o.student_id, o.enrollment_id,
  o.submission_text, o.file_url, o.submitted_at, o.status, o.grade, o.feedback,
  o.graded_by, o.graded_at, o.created_at, o.image_url, o.link_url, o.score
from old_public.assignment_submissions o
join move.row_hub rh on rh.tbl = 'assignment_submissions' and rh.id = o.id;

-- assignment_resources
insert into public.assignment_resources (
  id, hub_id, assignment_id, title, file_url, resource_type, created_at)
select
  o.id, rh.hub_id, o.assignment_id, o.title, o.file_url, o.resource_type, o.created_at
from old_public.assignment_resources o
join move.row_hub rh on rh.tbl = 'assignment_resources' and rh.id = o.id;

-- presentations
insert into public.presentations (
  id, hub_id, classroom_id, cohort_id, schedule_id, title, instructions, max_score,
  pass_score, status, created_by, created_at, updated_at)
select
  o.id, rh.hub_id, o.classroom_id, o.cohort_id, o.schedule_id, o.title,
  o.instructions, o.max_score, o.pass_score, o.status, o.created_by, o.created_at,
  o.updated_at
from old_public.presentations o
join move.row_hub rh on rh.tbl = 'presentations' and rh.id = o.id;

-- presentation_grades
insert into public.presentation_grades (
  id, hub_id, classroom_id, presentation_id, student_id, score, feedback, status,
  graded_by, graded_at, created_at, updated_at)
select
  o.id, rh.hub_id, rh.classroom_id, o.presentation_id, o.student_id, o.score,
  o.feedback, o.status, o.graded_by, o.graded_at, o.created_at, o.updated_at
from old_public.presentation_grades o
join move.row_hub rh on rh.tbl = 'presentation_grades' and rh.id = o.id;

-- student_risk_flags
insert into public.student_risk_flags (
  id, hub_id, classroom_id, cohort_id, student_id, enrollment_id, reason, detail,
  flagged_at, last_seen_at, resolved_at, dismissed_at, dismissed_by)
select
  o.id, rh.hub_id, o.classroom_id, o.cohort_id, o.student_id, o.enrollment_id,
  o.reason, o.detail, o.flagged_at, o.last_seen_at, o.resolved_at, o.dismissed_at,
  o.dismissed_by
from old_public.student_risk_flags o
join move.row_hub rh on rh.tbl = 'student_risk_flags' and rh.id = o.id;

-- dropout_cases
insert into public.dropout_cases (
  id, hub_id, enrollment_id, cohort_id, classroom_id, student_id, token, status,
  detected_at, last_attended_at, choice_note, chosen_at, messages_sent,
  last_messaged_at, next_cohort_id, resolved_by, resolved_at, resolution_note)
select
  o.id, rh.hub_id, o.enrollment_id, o.cohort_id, o.classroom_id, o.student_id,
  o.token, o.status, o.detected_at, o.last_attended_at, o.choice_note, o.chosen_at,
  o.messages_sent, o.last_messaged_at, o.next_cohort_id, o.resolved_by, o.resolved_at,
  o.resolution_note
from old_public.dropout_cases o
join move.row_hub rh on rh.tbl = 'dropout_cases' and rh.id = o.id;

insert into move.loaded values ('attendance_sessions'), ('attendance_records'), ('assignments'), ('assignment_submissions'), ('assignment_resources'), ('presentations'), ('presentation_grades'), ('student_risk_flags'), ('dropout_cases');

select tbl, count(*) as rows from (
  select 'attendance_sessions' as tbl from public.attendance_sessions
  union all
  select 'attendance_records' as tbl from public.attendance_records
  union all
  select 'assignments' as tbl from public.assignments
  union all
  select 'assignment_submissions' as tbl from public.assignment_submissions
  union all
  select 'assignment_resources' as tbl from public.assignment_resources
  union all
  select 'presentations' as tbl from public.presentations
  union all
  select 'presentation_grades' as tbl from public.presentation_grades
  union all
  select 'student_risk_flags' as tbl from public.student_risk_flags
  union all
  select 'dropout_cases' as tbl from public.dropout_cases
) x group by tbl order by tbl;
commit;
