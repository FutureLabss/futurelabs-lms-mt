-- =============================================================================
-- 20261110000018_platform_audit_logs.sql
-- The platform's audit trail (/platform/audit).
--
-- * platform_audit_logs: actions that belong to no hub (granting or removing a
--   platform admin). audit_logs needs a hub_id, so these cannot go there. A
--   platform table like platform_admins: no hub_id, platform admins read, and
--   only SECURITY DEFINER functions write.
-- * platform_list_audit_logs: those rows plus the hub-level platform actions
--   already in audit_logs (create/configure/suspend a hub, owner invitations,
--   hub secrets: entity_type 'hub'; and impersonate_user), across every hub.
-- =============================================================================

create table public.platform_audit_logs (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid references auth.users (id) on delete set null,
  action      text not null,
  details     jsonb not null default '{}'::jsonb,
  created_at  timestamptz not null default now()
);
create index platform_audit_logs_created_idx on public.platform_audit_logs (created_at desc);

alter table public.platform_audit_logs enable row level security;
create policy "Platform admins read platform audit logs" on public.platform_audit_logs for select
  using ((select is_platform_admin()));

create or replace function public.platform_list_audit_logs(p_hub_id uuid default null, p_limit integer default 300)
returns table (id uuid, hub_id uuid, hub_name text, user_id uuid, user_email text, action text,
               entity_type text, entity_id uuid, details jsonb, created_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  return query
  select * from (
    select pl.id, null::uuid, null::text, pl.user_id, u.email::text, pl.action,
           'platform'::text, null::uuid, pl.details, pl.created_at
    from platform_audit_logs pl
    left join auth.users u on u.id = pl.user_id
    where p_hub_id is null
    union all
    select al.id, al.hub_id, h.name, al.user_id, u.email::text, al.action,
           al.entity_type, al.entity_id, al.details, al.created_at
    from audit_logs al
    join hubs h on h.id = al.hub_id
    left join auth.users u on u.id = al.user_id
    where (al.entity_type = 'hub' or al.action = 'impersonate_user')
      and (p_hub_id is null or al.hub_id = p_hub_id)
  ) x
  order by x.created_at desc
  limit least(greatest(p_limit, 1), 1000);
end $$;

revoke execute on function public.platform_list_audit_logs(uuid, integer) from public, anon;
grant  execute on function public.platform_list_audit_logs(uuid, integer) to authenticated;
