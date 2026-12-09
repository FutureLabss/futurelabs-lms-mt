-- =============================================================================
-- 20261110000019_platform_admins_management.sql
-- Platform admins manage each other (/platform/admins) instead of SQL.
--
-- * Adding needs an existing sign-in: platform admins are not invited by email.
-- * The last platform admin cannot be removed (nobody could add one back
--   without SQL). The table lock stops two admins removing each other at once.
-- * Both are recorded in platform_audit_logs (0018).
-- * The table itself becomes read-only to platform admins: the 0001 "for all"
--   policy let a direct REST call skip the last-admin check and the audit row.
-- =============================================================================

drop policy "Platform admins manage platform admins" on public.platform_admins;
create policy "Platform admins read platform admins" on public.platform_admins for select
  using ((select is_platform_admin()));

create or replace function public.platform_list_admins()
returns table (user_id uuid, email text, full_name text, granted_by_email text, granted_at timestamptz)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  return query
  select pa.user_id, u.email::text, p.full_name, g.email::text, pa.granted_at
  from platform_admins pa
  join auth.users u on u.id = pa.user_id
  left join profiles p on p.user_id = pa.user_id
  left join auth.users g on g.id = pa.granted_by
  order by pa.granted_at;
end $$;

create or replace function public.platform_add_admin(p_email text)
returns uuid
language plpgsql security definer set search_path = public as $$
declare
  _email text := lower(trim(p_email));
  _user  uuid;
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  select id into _user from auth.users where lower(email) = _email;
  if _user is null then
    raise exception 'No sign-in uses % yet. Create one in Supabase Auth first', _email;
  end if;
  if exists (select 1 from platform_admins where user_id = _user) then
    raise exception '% is already a platform admin', _email;
  end if;

  insert into platform_admins (user_id, granted_by) values (_user, auth.uid());
  insert into platform_audit_logs (user_id, action, details)
  values (auth.uid(), 'add_platform_admin', jsonb_build_object('target_user_id', _user, 'email', _email));
  return _user;
end $$;

create or replace function public.platform_remove_admin(p_user_id uuid)
returns void
language plpgsql security definer set search_path = public as $$
declare
  _email text := (select email::text from auth.users where id = p_user_id);
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  lock table platform_admins in exclusive mode;
  if not exists (select 1 from platform_admins where user_id = p_user_id) then
    raise exception 'Not a platform admin';
  end if;
  if (select count(*) from platform_admins) <= 1 then
    raise exception 'The last platform admin cannot be removed';
  end if;

  delete from platform_admins where user_id = p_user_id;
  insert into platform_audit_logs (user_id, action, details)
  values (auth.uid(), 'remove_platform_admin', jsonb_build_object('target_user_id', p_user_id, 'email', _email));
end $$;

revoke execute on function public.platform_list_admins()       from public, anon;
revoke execute on function public.platform_add_admin(text)     from public, anon;
revoke execute on function public.platform_remove_admin(uuid)  from public, anon;
grant  execute on function public.platform_list_admins()       to authenticated;
grant  execute on function public.platform_add_admin(text)     to authenticated;
grant  execute on function public.platform_remove_admin(uuid)  to authenticated;
