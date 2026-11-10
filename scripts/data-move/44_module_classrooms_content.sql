-- =============================================================================
-- 44_module_classrooms_content.sql — migration module 0007.
-- Tables: classrooms, classroom_staff, classroom_permissions, classroom_students,
--         cohorts, cohort_students, curricula, tracks, modules, units, lessons,
--         schedules
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- tracks/modules/units/lessons gain classroom_id: carried down from their curriculum.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- classrooms
insert into public.classrooms (
  id, hub_id, program_id, name, description, location, gps_lat, gps_lng,
  attendance_radius_metres, geofencing_enabled, status, created_by, created_at,
  updated_at)
select
  o.id, rh.hub_id, o.program_id, o.name, o.description, o.location, o.gps_lat,
  o.gps_lng, o.attendance_radius_metres, o.geofencing_enabled, o.status, o.created_by,
  o.created_at, o.updated_at
from old_public.classrooms o
join move.row_hub rh on rh.tbl = 'classrooms' and rh.id = o.id;

-- classroom_staff
insert into public.classroom_staff (
  id, hub_id, classroom_id, staff_id, user_id, staff_type, assigned_by, assigned_at,
  status)
select
  o.id, rh.hub_id, o.classroom_id, o.staff_id, o.user_id, o.staff_type, o.assigned_by,
  o.assigned_at, o.status
from old_public.classroom_staff o
join move.row_hub rh on rh.tbl = 'classroom_staff' and rh.id = o.id;

-- classroom_permissions
insert into public.classroom_permissions (
  id, hub_id, classroom_staff_id, can_create_lessons, can_edit_cohorts, can_schedule,
  can_create_assignments, can_start_attendance, can_view_students)
select
  o.id, rh.hub_id, o.classroom_staff_id, o.can_create_lessons, o.can_edit_cohorts,
  o.can_schedule, o.can_create_assignments, o.can_start_attendance,
  o.can_view_students
from old_public.classroom_permissions o
join move.row_hub rh on rh.tbl = 'classroom_permissions' and rh.id = o.id;

-- classroom_students
insert into public.classroom_students (
  id, hub_id, classroom_id, student_id, enrollment_id, joined_at)
select
  o.id, rh.hub_id, o.classroom_id, o.student_id, o.enrollment_id, o.joined_at
from old_public.classroom_students o
join move.row_hub rh on rh.tbl = 'classroom_students' and rh.id = o.id;

-- cohorts
insert into public.cohorts (
  id, hub_id, program_id, cohort_label, start_date, end_date, created_at, updated_at,
  classroom_id, status, scope_type, scope_id, capacity, primary_tutor_id)
select
  o.id, rh.hub_id, o.program_id, o.cohort_label, o.start_date, o.end_date,
  o.created_at, o.updated_at, o.classroom_id, o.status, o.scope_type, o.scope_id,
  o.capacity, o.primary_tutor_id
from old_public.cohorts o
join move.row_hub rh on rh.tbl = 'cohorts' and rh.id = o.id;

-- cohort_students
insert into public.cohort_students (
  id, hub_id, cohort_id, student_id, enrollment_id, joined_at, status,
  auto_graduation_status, graduation_override, graduation_override_by,
  graduation_override_at, graduation_override_reason)
select
  o.id, rh.hub_id, o.cohort_id, o.student_id, o.enrollment_id, o.joined_at, o.status,
  o.auto_graduation_status, o.graduation_override, o.graduation_override_by,
  o.graduation_override_at, o.graduation_override_reason
from old_public.cohort_students o
join move.row_hub rh on rh.tbl = 'cohort_students' and rh.id = o.id;

-- curricula
insert into public.curricula (
  id, hub_id, classroom_id, title, description, created_by, created_at, updated_at)
select
  o.id, rh.hub_id, o.classroom_id, o.title, o.description, o.created_by, o.created_at,
  o.updated_at
from old_public.curricula o
join move.row_hub rh on rh.tbl = 'curricula' and rh.id = o.id;

-- tracks
insert into public.tracks (
  id, hub_id, classroom_id, curriculum_id, title, description, order_index,
  created_at, updated_at)
select
  o.id, rh.hub_id, rh.classroom_id, o.curriculum_id, o.title, o.description,
  o.order_index, o.created_at, o.updated_at
from old_public.tracks o
join move.row_hub rh on rh.tbl = 'tracks' and rh.id = o.id;

-- modules
insert into public.modules (
  id, hub_id, classroom_id, track_id, title, description, order_index, created_at,
  updated_at)
select
  o.id, rh.hub_id, rh.classroom_id, o.track_id, o.title, o.description, o.order_index,
  o.created_at, o.updated_at
from old_public.modules o
join move.row_hub rh on rh.tbl = 'modules' and rh.id = o.id;

-- units
insert into public.units (
  id, hub_id, classroom_id, module_id, title, description, order_index, created_at,
  updated_at)
select
  o.id, rh.hub_id, rh.classroom_id, o.module_id, o.title, o.description,
  o.order_index, o.created_at, o.updated_at
from old_public.units o
join move.row_hub rh on rh.tbl = 'units' and rh.id = o.id;

-- lessons
insert into public.lessons (
  id, hub_id, classroom_id, unit_id, title, content, objectives, resources,
  order_index, created_by, created_at, updated_at, video_url, external_link)
select
  o.id, rh.hub_id, rh.classroom_id, o.unit_id, o.title, o.content, o.objectives,
  o.resources, o.order_index, o.created_by, o.created_at, o.updated_at, o.video_url,
  o.external_link
from old_public.lessons o
join move.row_hub rh on rh.tbl = 'lessons' and rh.id = o.id;

-- schedules
insert into public.schedules (
  id, hub_id, lesson_id, cohort_id, classroom_id, instructor_id, scheduled_date,
  start_time, end_time, location, meeting_link, status, created_by, created_at,
  updated_at, title, module_id, unit_id)
select
  o.id, rh.hub_id, o.lesson_id, o.cohort_id, o.classroom_id, o.instructor_id,
  o.scheduled_date, o.start_time, o.end_time, o.location, o.meeting_link, o.status,
  o.created_by, o.created_at, o.updated_at, o.title, o.module_id, o.unit_id
from old_public.schedules o
join move.row_hub rh on rh.tbl = 'schedules' and rh.id = o.id;

insert into move.loaded values ('classrooms'), ('classroom_staff'), ('classroom_permissions'), ('classroom_students'), ('cohorts'), ('cohort_students'), ('curricula'), ('tracks'), ('modules'), ('units'), ('lessons'), ('schedules');

select tbl, count(*) as rows from (
  select 'classrooms' as tbl from public.classrooms
  union all
  select 'classroom_staff' as tbl from public.classroom_staff
  union all
  select 'classroom_permissions' as tbl from public.classroom_permissions
  union all
  select 'classroom_students' as tbl from public.classroom_students
  union all
  select 'cohorts' as tbl from public.cohorts
  union all
  select 'cohort_students' as tbl from public.cohort_students
  union all
  select 'curricula' as tbl from public.curricula
  union all
  select 'tracks' as tbl from public.tracks
  union all
  select 'modules' as tbl from public.modules
  union all
  select 'units' as tbl from public.units
  union all
  select 'lessons' as tbl from public.lessons
  union all
  select 'schedules' as tbl from public.schedules
) x group by tbl order by tbl;
commit;
