-- =============================================================================
-- 20261110000017_platform_onboarding.sql
-- Step 14: platform admins open and run hubs (/platform/hubs on the root domain).
--
-- * platform_create_hub: hub + settings + the owner's invitation in one
--   transaction. The slug checks (format, reserved words) are the hubs table's own.
-- * platform_invite_owner: another owner invitation (lost or expired email).
-- * platform_set_hub_status: trial / active / suspended (suspended hubs resolve
--   for nobody: current_hub_id() and get_my_hubs() already skip them).
-- * platform_update_hub_settings: the settings a platform admin fills in while
--   onboarding (branding, bank, sender, certificate, the reconciliation switch).
--   Owners/admins keep editing their own row through RLS afterwards.
-- * hub_secret_names: which Vault secrets a hub has, never their values
--   (service role only; the hub-secrets Edge Function reports it).
-- Every function checks is_platform_admin() itself: SECURITY DEFINER bypasses RLS.
-- Audit rows carry details.hub_id, which audit_hub_from_entity turns into hub_id.
-- =============================================================================

create or replace function public.platform_list_hubs()
returns table (hub_id uuid, slug text, name text, status text, plan text, created_at timestamptz,
               currency text, locale text, time_zone text, branding jsonb, payment_bank jsonb,
               email_from text, certificate_template jsonb, invoice_prefix text,
               bank_reconciliation_enabled boolean,
               owners text[], members integer, pending_invitations jsonb)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  return query
  select h.id, h.slug, h.name, h.status, h.plan, h.created_at,
         s.currency, s.locale, s.time_zone, s.branding, s.payment_bank,
         s.email_from, s.certificate_template, s.invoice_prefix,
         coalesce(s.bank_reconciliation_enabled, false),
         (select array_agg(coalesce(nullif(trim(p.full_name), ''), u.email::text) order by u.email)
            from hub_memberships m
            join auth.users u on u.id = m.user_id
            left join profiles p on p.user_id = m.user_id
           where m.hub_id = h.id and m.role = 'owner' and m.status = 'active'),
         (select count(distinct m.user_id)::int from hub_memberships m
           where m.hub_id = h.id and m.status = 'active'),
         coalesce((select jsonb_agg(jsonb_build_object(
                     'id', i.id, 'email', i.email, 'role', i.hub_role,
                     'token', i.token, 'expires_at', i.expires_at) order by i.created_at desc)
                     from hub_invitations i
                    where i.hub_id = h.id and i.accepted_at is null and i.expires_at > now()),
                  '[]'::jsonb)
  from hubs h
  left join hub_settings s on s.hub_id = h.id
  order by h.created_at desc;
end $$;

create or replace function public.platform_create_hub(
  p_slug text, p_name text, p_owner_email text,
  p_currency text, p_locale text, p_time_zone text,
  p_status text default 'trial')
returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  _hub   uuid;
  _token text;
  _email text := lower(trim(p_owner_email));
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  if coalesce(trim(p_name), '') = '' then raise exception 'A hub needs a name'; end if;
  if _email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'Owner email is not valid'; end if;
  if p_locale !~ '^[a-z]{2,3}(-[A-Z]{2})?$' then raise exception 'Locale must look like en-NG'; end if;
  if not exists (select 1 from pg_timezone_names where name = p_time_zone) then
    raise exception 'Unknown time zone %', p_time_zone;
  end if;

  insert into hubs (slug, name, status)
  values (lower(trim(p_slug)), trim(p_name), p_status)
  returning id into _hub;

  insert into hub_settings (hub_id, currency, locale, time_zone, branding)
  values (_hub, upper(trim(p_currency)), p_locale, p_time_zone,
          jsonb_build_object('name', trim(p_name)));

  insert into hub_invitations (hub_id, email, hub_role, invited_by)
  values (_hub, _email, 'owner', auth.uid())
  returning token into _token;

  insert into audit_logs (user_id, action, entity_type, entity_id, details)
  values (auth.uid(), 'create_hub', 'hub', _hub,
          jsonb_build_object('hub_id', _hub, 'slug', lower(trim(p_slug)), 'owner_email', _email));

  return jsonb_build_object('hub_id', _hub, 'slug', lower(trim(p_slug)), 'token', _token);
end $$;

create or replace function public.platform_invite_owner(p_hub_id uuid, p_email text)
returns text
language plpgsql security definer set search_path = public as $$
declare
  _token text;
  _email text := lower(trim(p_email));
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  if not exists (select 1 from hubs where id = p_hub_id) then raise exception 'Hub not found'; end if;
  if _email !~ '^[^@\s]+@[^@\s]+\.[^@\s]+$' then raise exception 'Email is not valid'; end if;

  insert into hub_invitations (hub_id, email, hub_role, invited_by)
  values (p_hub_id, _email, 'owner', auth.uid())
  returning token into _token;

  insert into audit_logs (user_id, action, entity_type, entity_id, details)
  values (auth.uid(), 'invite_hub_owner', 'hub', p_hub_id,
          jsonb_build_object('hub_id', p_hub_id, 'email', _email));
  return _token;
end $$;

create or replace function public.platform_set_hub_status(p_hub_id uuid, p_status text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  update hubs set status = p_status where id = p_hub_id;
  if not found then raise exception 'Hub not found'; end if;
  insert into audit_logs (user_id, action, entity_type, entity_id, details)
  values (auth.uid(), 'set_hub_status', 'hub', p_hub_id,
          jsonb_build_object('hub_id', p_hub_id, 'status', p_status));
end $$;

-- p_patch keys: name, branding, currency, locale, time_zone, payment_bank,
-- paystack_public_key, email_from, certificate_template, invoice_prefix,
-- bank_reconciliation_enabled. A key that is absent is left alone; a JSON null
-- clears the nullable ones (payment_bank, paystack_public_key, email_from).
create or replace function public.platform_update_hub_settings(p_hub_id uuid, p_patch jsonb)
returns void
language plpgsql security definer set search_path = public as $$
declare
  _unknown text[] := array(select k from jsonb_object_keys(p_patch) k
                           where k not in ('name', 'branding', 'currency', 'locale', 'time_zone',
                                           'payment_bank', 'paystack_public_key', 'email_from',
                                           'certificate_template', 'invoice_prefix',
                                           'bank_reconciliation_enabled'));
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  if cardinality(_unknown) > 0 then raise exception 'Unknown settings: %', array_to_string(_unknown, ', '); end if;
  if p_patch ? 'time_zone'
     and not exists (select 1 from pg_timezone_names where name = p_patch->>'time_zone') then
    raise exception 'Unknown time zone %', p_patch->>'time_zone';
  end if;

  if p_patch ? 'name' then
    update hubs set name = trim(p_patch->>'name') where id = p_hub_id;
  end if;

  update hub_settings s set
    branding             = case when p_patch ? 'branding' then coalesce(p_patch->'branding', '{}'::jsonb) else s.branding end,
    currency             = case when p_patch ? 'currency' then upper(trim(p_patch->>'currency')) else s.currency end,
    locale               = case when p_patch ? 'locale' then p_patch->>'locale' else s.locale end,
    time_zone            = case when p_patch ? 'time_zone' then p_patch->>'time_zone' else s.time_zone end,
    payment_bank         = case when p_patch ? 'payment_bank' then nullif(p_patch->'payment_bank', 'null'::jsonb) else s.payment_bank end,
    paystack_public_key  = case when p_patch ? 'paystack_public_key' then nullif(trim(p_patch->>'paystack_public_key'), '') else s.paystack_public_key end,
    email_from           = case when p_patch ? 'email_from' then nullif(trim(p_patch->>'email_from'), '') else s.email_from end,
    certificate_template = case when p_patch ? 'certificate_template' then coalesce(p_patch->'certificate_template', '{}'::jsonb) else s.certificate_template end,
    invoice_prefix       = case when p_patch ? 'invoice_prefix' then p_patch->>'invoice_prefix' else s.invoice_prefix end,
    bank_reconciliation_enabled = case when p_patch ? 'bank_reconciliation_enabled'
                                       then (p_patch->>'bank_reconciliation_enabled')::boolean
                                       else s.bank_reconciliation_enabled end,
    updated_at           = now()
  where s.hub_id = p_hub_id;
  if not found then raise exception 'Hub not found'; end if;

  insert into audit_logs (user_id, action, entity_type, entity_id, details)
  values (auth.uid(), 'update_hub_settings', 'hub', p_hub_id,
          jsonb_build_object('hub_id', p_hub_id, 'keys', (select jsonb_agg(k) from jsonb_object_keys(p_patch) k)));
end $$;

create or replace function public.hub_secret_names(p_hub_id uuid)
returns text[]
language sql stable security definer set search_path = public, vault as $$
  select coalesce(array_agg(substr(name, length(format('hub/%s/', p_hub_id)) + 1) order by name), '{}')
  from vault.secrets
  where name like format('hub/%s/%%', p_hub_id);
$$;

revoke execute on function public.platform_list_hubs()                                       from public, anon;
revoke execute on function public.platform_create_hub(text, text, text, text, text, text, text) from public, anon;
revoke execute on function public.platform_invite_owner(uuid, text)                          from public, anon;
revoke execute on function public.platform_set_hub_status(uuid, text)                        from public, anon;
revoke execute on function public.platform_update_hub_settings(uuid, jsonb)                  from public, anon;
revoke execute on function public.hub_secret_names(uuid)                                     from public, anon, authenticated;
grant  execute on function public.platform_list_hubs()                                       to authenticated;
grant  execute on function public.platform_create_hub(text, text, text, text, text, text, text) to authenticated;
grant  execute on function public.platform_invite_owner(uuid, text)                          to authenticated;
grant  execute on function public.platform_set_hub_status(uuid, text)                        to authenticated;
grant  execute on function public.platform_update_hub_settings(uuid, jsonb)                  to authenticated;
grant  execute on function public.hub_secret_names(uuid)                                     to service_role;
