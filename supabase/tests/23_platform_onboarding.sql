-- =============================================================================
-- Platform onboarding (0017). Only platform admins create, list, suspend and
-- configure hubs; a new hub gets its settings and an owner invitation in one go;
-- the hubs table's slug rules (format, reserved words) still apply; accepting
-- the invitation makes the person that hub's owner and nothing else.
-- =============================================================================
begin;
select plan(15);

\set hub_a    '''aaaaaaaa-0000-0000-0000-000000000001'''
\set platform '''77777777-0000-0000-0000-000000000077'''
\set owner_a  '''a0000000-0000-0000-0001-000000000091'''
\set newbie   '''a0000000-0000-0000-0001-000000000092'''

insert into hubs (id, slug, name, status) values (:hub_a, 'hub-a', 'Hub A', 'active');
insert into hub_settings (hub_id, currency, locale, time_zone) values (:hub_a, 'NGN', 'en-NG', 'Africa/Lagos');
insert into auth.users (id, email, aud, role) values
  (:platform, 'platform@test.local', 'authenticated', 'authenticated'),
  (:owner_a,  'owner-a@test.local',  'authenticated', 'authenticated'),
  (:newbie,   'founder@new.test',    'authenticated', 'authenticated');
insert into platform_admins (user_id) values (:platform);
insert into hub_memberships (hub_id, user_id, role, status) values (:hub_a, :owner_a, 'owner', 'active');

create or replace function pg_temp.act_as(p_user uuid, p_header text) returns void
language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims',
    json_build_object('sub', p_user, 'role', 'authenticated')::text, true);
  perform set_config('request.jwt.claim.sub', p_user::text, true);
  perform set_config('request.headers',
    case when p_header is null then '{}' else json_build_object('x-hub-id', p_header)::text end, true);
  execute 'set local role authenticated';
end $$;
create or replace function pg_temp.act_as_owner() returns void
language plpgsql as $$
begin
  execute 'reset role';
  perform set_config('request.jwt.claims', '', true);
  perform set_config('request.jwt.claim.sub', '', true);
  perform set_config('request.headers', '', true);
end $$;

-- ---------------------------------------------------------------------------
-- A hub owner is not a platform admin
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:owner_a, :hub_a);
select throws_ok($$select * from platform_list_hubs()$$, 'P0001', 'Platform admins only',
                 'a hub owner cannot list every hub');
select throws_ok($$select platform_create_hub('sneaky', 'Sneaky', 'x@y.test', 'NGN', 'en-NG', 'Africa/Lagos')$$,
                 'P0001', 'Platform admins only', 'a hub owner cannot create hubs');
select throws_ok(format($$select platform_update_hub_settings(%L, '{"bank_reconciliation_enabled": true}')$$, :hub_a),
                 'P0001', 'Platform admins only', 'a hub owner cannot use the platform settings door');
select throws_ok(format($$select platform_set_hub_status(%L, 'suspended')$$, :hub_a),
                 'P0001', 'Platform admins only', 'a hub owner cannot suspend a hub');

-- ---------------------------------------------------------------------------
-- Platform admin creates a hub
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:platform, null);
select platform_create_hub('new-academy', 'New Academy', ' Founder@New.test ', 'kes', 'en-KE', 'Africa/Nairobi')
  as created \gset
-- read back as the table owner: a platform admin without x-hub-id sees no hub's settings rows
select pg_temp.act_as_owner();
select is((select count(*)::int from hubs where slug = 'new-academy' and status = 'trial'), 1,
          'the hub is created as a trial');
select results_eq($$select currency, locale, time_zone, branding->>'name' from hub_settings s
                    join hubs h on h.id = s.hub_id where h.slug = 'new-academy'$$,
                  $$values ('KES'::text, 'en-KE'::text, 'Africa/Nairobi'::text, 'New Academy'::text)$$,
                  'its settings carry the currency, locale, time zone and name');
select results_eq($$select email, hub_role from hub_invitations i join hubs h on h.id = i.hub_id
                    where h.slug = 'new-academy'$$,
                  $$values ('founder@new.test'::text, 'owner'::text)$$,
                  'an owner invitation is waiting for the (normalised) email');
select pg_temp.act_as(:platform, null);
select throws_ok($$select platform_create_hub('admin', 'Clash', 'a@b.test', 'NGN', 'en-NG', 'Africa/Lagos')$$,
                 '23514', null, 'a reserved word is refused as a slug');
select throws_ok($$select platform_create_hub('tz-typo', 'Typo', 'a@b.test', 'NGN', 'en-NG', 'Africa/Lagoss')$$,
                 'P0001', 'Unknown time zone Africa/Lagoss', 'an unknown time zone is refused');
select is((select members from platform_list_hubs() where slug = 'new-academy'), 0,
          'the platform list shows the new hub, with no members yet');

-- settings and the reconciliation switch through the platform door
select platform_update_hub_settings((:'created'::jsonb->>'hub_id')::uuid,
  '{"payment_bank": {"bank": "B", "account_name": "N", "account_number": "1"}, "bank_reconciliation_enabled": true}');
select pg_temp.act_as_owner();
select results_eq($$select payment_bank->>'account_number', bank_reconciliation_enabled from hub_settings s
                    join hubs h on h.id = s.hub_id where h.slug = 'new-academy'$$,
                  $$values ('1'::text, true)$$,
                  'a platform admin fills in bank details and switches reconciliation on');
select pg_temp.act_as(:platform, null);
select throws_ok(format($$select platform_update_hub_settings(%L, '{"hub_id": "x"}')$$, :hub_a),
                 'P0001', 'Unknown settings: hub_id', 'only known settings can be patched');

-- ---------------------------------------------------------------------------
-- The founder accepts and becomes the owner of that hub only
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:newbie, null);
select accept_hub_invitation(:'created'::jsonb->>'token', :newbie);
select results_eq($$select h.slug, m.role from hub_memberships m join hubs h on h.id = m.hub_id
                    where m.user_id = 'a0000000-0000-0000-0001-000000000092' and m.status = 'active'$$,
                  $$values ('new-academy'::text, 'owner'::text)$$,
                  'accepting makes the founder owner of the new hub, and of nothing else');

-- ---------------------------------------------------------------------------
-- Suspension
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:platform, null);
select platform_set_hub_status((:'created'::jsonb->>'hub_id')::uuid, 'suspended');
select pg_temp.act_as(:newbie, null);
select is((select count(*)::int from get_my_hubs()), 0, 'a suspended hub disappears from its owner''s hub list');
select pg_temp.act_as_owner();
select is((select count(*)::int from audit_logs where action in ('create_hub', 'update_hub_settings', 'set_hub_status')
             and hub_id = (:'created'::jsonb->>'hub_id')::uuid), 3,
          'creating, configuring and suspending are audited in that hub');

select * from finish();
rollback;
