-- =============================================================================
-- 20_hubs_memberships.sql — hubs with the same ids; memberships rebuilt from
-- hub_members (one hub per user) + user_roles (global roles).
-- FutureLabs keeps 00000000-0000-0000-0000-000000000001 — as DATA, never a default.
-- =============================================================================
begin;

insert into hubs (id, slug, name, status, plan, created_at)
select id, slug, name,
       case when status in ('trial', 'active', 'suspended') then status else 'active' end,
       plan, created_at
from old_public.hubs
on conflict (id) do nothing;

-- 1. hub-level roles from hub_members: owner -> owner, admin -> admin, manager -> manager
--    ('member' carries no role of its own; their user_roles below give it)
insert into hub_memberships (hub_id, user_id, role, status)
select hm.hub_id, hm.user_id, hm.role, 'active'
from old_public.hub_members hm
where hm.role in ('owner', 'admin', 'manager')
on conflict (hub_id, user_id, role) do nothing;

-- 2. global user_roles become roles in the hub the user belongs to
insert into hub_memberships (hub_id, user_id, role, status)
select hm.hub_id, ur.user_id,
       case ur.role::text
         when 'admin'        then 'admin'
         when 'staff'        then 'staff'
         when 'marketing'    then 'marketing'
         when 'student'      then 'student'
         when 'organization' then 'sponsor'
       end,
       'active'
from old_public.user_roles ur
join old_public.hub_members hm on hm.user_id = ur.user_id
where ur.role::text in ('admin', 'staff', 'marketing', 'student', 'organization')
on conflict (hub_id, user_id, role) do nothing;

-- 3. students with no hub_members row: the hub of their enrollment(s)
insert into hub_memberships (hub_id, user_id, role, status)
select distinct e.hub_id, e.student_user_id, 'student', 'active'   -- ASSUMED column: student_user_id
from old_public.enrollments e
where e.student_user_id is not null
on conflict (hub_id, user_id, role) do nothing;

-- 4. platform admins
insert into platform_admins (user_id, granted_at)
select user_id, now() from old_public.superadmins
on conflict (user_id) do nothing;

-- Report: anyone with a login but no membership needs a decision before cut-over
select u.id, u.email
from auth.users u
where not exists (select 1 from hub_memberships m where m.user_id = u.id)
  and not exists (select 1 from platform_admins p where p.user_id = u.id);
commit;
