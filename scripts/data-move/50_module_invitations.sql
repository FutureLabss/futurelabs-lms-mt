-- =============================================================================
-- 50_module_invitations.sql — migration module 0013.
-- Tables: hub_invitations, pending_admin_invites, staff_invitations
-- Generated column lists: every column the old and new tables share, minus generated
-- columns; hub_id (and classroom_id where the new table gained it) from
-- move.row_hub (35_resolve_hubs.sql). Replica mode: no triggers, no FK checks, no
-- notifications; 50_validate.sql re-checks every FK between loaded tables.
-- Old demo and 'member' invitations are listed, not loaded.
-- =============================================================================
begin;
set local session_replication_role = replica;

-- hub_invitations: demo invitations go with the demo rule (decision 2). Old
-- 'member' invitations carried no role and the new check refuses them: they are
-- listed below and NOT loaded (a pending one is re-sent with a real role).
select o.hub_id, o.email, o.hub_role, o.accepted_at, o.expires_at
from old_public.hub_invitations o
where o.is_demo or o.hub_role not in ('owner','admin','manager','staff','marketing','student','sponsor');
-- hub_invitations
insert into public.hub_invitations (
  id, hub_id, email, token, hub_role, accepted_at, expires_at, created_at)
select
  o.id, rh.hub_id, o.email, o.token, o.hub_role, o.accepted_at, o.expires_at,
  o.created_at
from old_public.hub_invitations o
join move.row_hub rh on rh.tbl = 'hub_invitations' and rh.id = o.id
where not o.is_demo
  and o.hub_role in ('owner','admin','manager','staff','marketing','student','sponsor');

-- pending_admin_invites: old invites were global: each goes to its inviter's hub (35)
insert into public.pending_admin_invites (
  id, hub_id, email, invited_by, invited_at, accepted_at)
select
  o.id, rh.hub_id, o.email, o.invited_by, o.invited_at, o.accepted_at
from old_public.pending_admin_invites o
join move.row_hub rh on rh.tbl = 'pending_admin_invites' and rh.id = o.id;

-- staff_invitations
insert into public.staff_invitations (
  id, hub_id, staff_id, classroom_id, staff_type, invited_by, token, status,
  expires_at, accepted_at, created_at)
select
  o.id, rh.hub_id, o.staff_id, o.classroom_id, o.staff_type, o.invited_by, o.token,
  o.status, o.expires_at, o.accepted_at, o.created_at
from old_public.staff_invitations o
join move.row_hub rh on rh.tbl = 'staff_invitations' and rh.id = o.id;

insert into move.loaded values ('hub_invitations'), ('pending_admin_invites'), ('staff_invitations');

select tbl, count(*) as rows from (
  select 'hub_invitations' as tbl from public.hub_invitations
  union all
  select 'pending_admin_invites' as tbl from public.pending_admin_invites
  union all
  select 'staff_invitations' as tbl from public.staff_invitations
) x group by tbl order by tbl;
commit;
