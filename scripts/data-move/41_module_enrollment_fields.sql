-- =============================================================================
-- 41_module_enrollment_fields.sql — migration module 0004.
-- Tables: custom_fields, field_values
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Shared fields are copied into each hub; values point at their own hub's copy.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- custom_fields: the hub's own fields
insert into public.custom_fields (
  id, hub_id, label, key, field_type, options, required, visible_to_student,
  visible_to_organization, active, sort_order, created_at)
select
  o.id, rh.hub_id, o.label, o.key, o.field_type, o.options, o.required,
  o.visible_to_student, o.visible_to_organization, o.active, o.sort_order,
  o.created_at
from old_public.custom_fields o
join move.row_hub rh on rh.tbl = 'custom_fields' and rh.id = o.id
where o.hub_id is not null;

-- custom_fields: shared fields (old hub_id NULL) become one copy in every hub
insert into public.custom_fields (
  id, hub_id, label, key, field_type, options, required, visible_to_student,
  visible_to_organization, active, sort_order, created_at)
select
  fm.new_id, fm.hub_id, o.label, o.key, o.field_type, o.options, o.required,
  o.visible_to_student, o.visible_to_organization, o.active, o.sort_order,
  o.created_at
from old_public.custom_fields o
join move.field_map fm on fm.old_id = o.id;

-- field_values
insert into public.field_values (
  id, hub_id, enrollment_id, field_id, value)
select
  o.id, rh.hub_id, o.enrollment_id, coalesce(fm.new_id, o.field_id), o.value
from old_public.field_values o
join move.row_hub rh on rh.tbl = 'field_values' and rh.id = o.id
left join move.field_map fm on fm.old_id = o.field_id and fm.hub_id = rh.hub_id;

insert into move.loaded values ('custom_fields'), ('field_values');

select tbl, count(*) as rows from (
  select 'custom_fields' as tbl from public.custom_fields
  union all
  select 'field_values' as tbl from public.field_values
) x group by tbl order by tbl;
commit;
