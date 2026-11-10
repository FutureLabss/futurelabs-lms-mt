-- =============================================================================
-- 20_hubs_memberships.sql — hubs with the same ids; memberships rebuilt from
-- hub_members (one hub per user, column hub_role) + user_roles (global app_role:
-- admin, student, organization, staff, marketing) + superadmins.
-- Old hubs.contact_email / logo_url go to hub_settings.branding in 30.
-- FutureLabs keeps 00000000-0000-0000-0000-000000000001 — as DATA, never a default.
-- =============================================================================
begin;

-- FutureLabs gets the slug 'futurelabs' whatever it was before: calendar event UIDs
-- end @<slug>-lms, so subscribers' events keep the UIDs they already have.
insert into hubs (id, slug, name, status, plan, created_at)
select id,
       case when id = '00000000-0000-0000-0000-000000000001' then 'futurelabs' else slug end,
       name,
       case when status in ('trial', 'active', 'suspended') then status else 'active' end,
       plan, created_at
from old_public.hubs
on conflict (id) do nothing;

-- 1. hub-level roles from hub_members: owner -> owner, admin -> admin, manager -> manager
--    ('member' carries no role of its own; their user_roles below give it).
--    demo_expires_at is not carried (decision 2: demo expiry dropped).
insert into hub_memberships (hub_id, user_id, role, status)
select hm.hub_id, hm.user_id, hm.hub_role, 'active'
from old_public.hub_members hm
where hm.hub_role in ('owner', 'admin', 'manager')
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

-- 3. students with no hub_members row: the hub of their enrollment(s). Old
--    enrollments had no hub_id (and the column was user_id): the hub is the programme's.
insert into hub_memberships (hub_id, user_id, role, status)
select distinct p.hub_id, e.user_id, 'student', 'active'
from old_public.enrollments e
join old_public.programs p on p.id = e.program_id
where e.user_id is not null and p.hub_id is not null
on conflict (hub_id, user_id, role) do nothing;

-- 3b. classroom members with no hub_members row: the classroom's hub
insert into hub_memberships (hub_id, user_id, role, status)
select distinct c.hub_id, cs.student_id, 'student', 'active'
from old_public.classroom_students cs
join old_public.classrooms c on c.id = cs.classroom_id
where c.hub_id is not null
on conflict (hub_id, user_id, role) do nothing;

insert into hub_memberships (hub_id, user_id, role, status)
select distinct c.hub_id, st.user_id, 'staff', 'active'
from old_public.classroom_staff st
join old_public.classrooms c on c.id = st.classroom_id
where st.user_id is not null and c.hub_id is not null
on conflict (hub_id, user_id, role) do nothing;

-- 4. superadmins: decision 1 gives the old superadmin powers to the hub OWNER,
--    so each becomes owner of the hub they belonged to; they also stay platform
--    admins (they run the platform: onboarding, suspensions, the reconciliation switch).
insert into hub_memberships (hub_id, user_id, role, status)
select hm.hub_id, s.user_id, 'owner', 'active'
from old_public.superadmins s
join old_public.hub_members hm on hm.user_id = s.user_id
on conflict (hub_id, user_id, role) do nothing;

insert into platform_admins (user_id, granted_at)
select user_id, now() from old_public.superadmins
on conflict (user_id) do nothing;

-- Report: anyone with a login but no membership needs a decision before cut-over
select u.id, u.email
from auth.users u
where not exists (select 1 from hub_memberships m where m.user_id = u.id)
  and not exists (select 1 from platform_admins p where p.user_id = u.id);
commit;
