-- =============================================================================
-- 49_module_activity_audit.sql — migration module 0012.
-- Tables: audit_logs, notifications, activity_events, activity_report_viewers,
--         calendar_feed_tokens
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old and new column lists match apart from hub_id.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- audit_logs: hub from the logged entity, else the acting user's hub (35)
insert into public.audit_logs (
  id, hub_id, user_id, action, entity_type, entity_id, details, created_at)
select
  o.id, rh.hub_id, o.user_id, o.action, o.entity_type, o.entity_id, o.details,
  o.created_at
from old_public.audit_logs o
join move.row_hub rh on rh.tbl = 'audit_logs' and rh.id = o.id;

-- notifications
insert into public.notifications (
  id, hub_id, user_id, enrollment_id, type, title, message, read, channel, sent_at,
  created_at, link, entity_id)
select
  o.id, rh.hub_id, o.user_id, o.enrollment_id, o.type, o.title, o.message, o.read,
  o.channel, o.sent_at, o.created_at, o.link, o.entity_id
from old_public.notifications o
join move.row_hub rh on rh.tbl = 'notifications' and rh.id = o.id;

-- activity_events
insert into public.activity_events (
  id, hub_id, actor_id, event_type, category, entity_type, entity_id, classroom_id,
  cohort_id, summary, details, created_at)
select
  o.id, rh.hub_id, o.actor_id, o.event_type, o.category, o.entity_type, o.entity_id,
  o.classroom_id, o.cohort_id, o.summary, o.details, o.created_at
from old_public.activity_events o
join move.row_hub rh on rh.tbl = 'activity_events' and rh.id = o.id;

-- activity_report_viewers
insert into public.activity_report_viewers (
  id, hub_id, user_id, granted_by, created_at)
select
  o.id, rh.hub_id, o.user_id, o.granted_by, o.created_at
from old_public.activity_report_viewers o
join move.row_hub rh on rh.tbl = 'activity_report_viewers' and rh.id = o.id;

-- calendar_feed_tokens: old tokens were one per user; the token's hub is the user's (35). New rows get an id
insert into public.calendar_feed_tokens (
  hub_id, user_id, token, created_at, last_accessed_at)
select
  rh.hub_id, o.user_id, o.token, o.created_at, o.last_accessed_at
from old_public.calendar_feed_tokens o
join move.row_hub rh on rh.tbl = 'calendar_feed_tokens' and rh.id = o.user_id;

insert into move.loaded values ('audit_logs'), ('notifications'), ('activity_events'), ('activity_report_viewers'), ('calendar_feed_tokens');

select tbl, count(*) as rows from (
  select 'audit_logs' as tbl from public.audit_logs
  union all
  select 'notifications' as tbl from public.notifications
  union all
  select 'activity_events' as tbl from public.activity_events
  union all
  select 'activity_report_viewers' as tbl from public.activity_report_viewers
  union all
  select 'calendar_feed_tokens' as tbl from public.calendar_feed_tokens
) x group by tbl order by tbl;
commit;
