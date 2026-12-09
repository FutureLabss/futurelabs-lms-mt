-- =============================================================================
-- Platform admin pages (0018-0020): platform admins manage each other (never
-- the last one, never by writing the table directly), every platform action is
-- in the platform audit trail, and job status says which hub missed which job.
-- =============================================================================
begin;
select plan(18);

\set hub_a    '''aaaaaaaa-0000-0000-0000-000000000001'''
\set platform '''77777777-0000-0000-0000-000000000077'''
\set owner_a  '''a0000000-0000-0000-0001-000000000091'''
\set second   '''a0000000-0000-0000-0001-000000000093'''

insert into hubs (id, slug, name, status, created_at)
  values (:hub_a, 'hub-a', 'Hub A', 'active', now() - interval '30 days');
select current_date as today, current_date - 1 as yesterday \gset
insert into hub_settings (hub_id, currency, locale, time_zone) values (:hub_a, 'NGN', 'en-NG', 'Africa/Lagos');
insert into auth.users (id, email, aud, role) values
  (:platform, 'platform@test.local', 'authenticated', 'authenticated'),
  (:owner_a,  'owner-a@test.local',  'authenticated', 'authenticated'),
  (:second,   'Second@Test.local',   'authenticated', 'authenticated');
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
-- A hub owner sees none of it
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:owner_a, :hub_a);
select throws_ok($$select * from platform_list_admins()$$, 'P0001', 'Platform admins only',
                 'a hub owner cannot list platform admins');
select throws_ok($$select platform_add_admin('owner-a@test.local')$$, 'P0001', 'Platform admins only',
                 'a hub owner cannot make themselves a platform admin');
select throws_ok($$select * from platform_list_audit_logs()$$, 'P0001', 'Platform admins only',
                 'a hub owner cannot read the platform audit trail');
select throws_ok($$select * from platform_job_status()$$, 'P0001', 'Platform admins only',
                 'a hub owner cannot read job status across hubs');
select is_empty($$select * from platform_audit_logs$$, 'a hub owner reads no platform audit rows');

-- ---------------------------------------------------------------------------
-- Platform admins
-- ---------------------------------------------------------------------------
select pg_temp.act_as(:platform, null);
select throws_ok($$select platform_remove_admin('77777777-0000-0000-0000-000000000077')$$,
                 'P0001', 'The last platform admin cannot be removed', 'the last platform admin stays');
select throws_ok($$select platform_add_admin('nobody@test.local')$$, 'P0001',
                 'No sign-in uses nobody@test.local yet. Create one in Supabase Auth first',
                 'adding needs an existing sign-in');
select is(platform_add_admin('  second@TEST.local '), :second::uuid, 'an existing sign-in is added by email, any case');
select throws_ok($$select platform_add_admin('second@test.local')$$, 'P0001',
                 'second@test.local is already a platform admin', 'adding twice is refused');
select results_eq($$select email, granted_by_email from platform_list_admins() order by granted_by_email nulls first$$,
                  $$values ('platform@test.local'::text, null::text), ('Second@Test.local'::text, 'platform@test.local'::text)$$,
                  'the list shows who granted each admin');

-- the table itself is read-only: no way round the checks and the audit row
delete from platform_admins where user_id = :second;
select throws_ok(format($$insert into platform_admins (user_id) values (%L)$$, :owner_a), '42501', null,
                 'a platform admin cannot insert into platform_admins directly');
select pg_temp.act_as_owner();
select results_eq($$select user_id from platform_admins order by user_id$$,
                  format($$values (%L::uuid), (%L::uuid)$$, :platform, :second),
                  'direct deletes and inserts on platform_admins do nothing');

select pg_temp.act_as(:second, null);
select platform_remove_admin(:platform);
select is((select count(*)::int from platform_list_admins()), 1, 'one platform admin can remove another while two remain');

-- ---------------------------------------------------------------------------
-- Audit trail
-- ---------------------------------------------------------------------------
select platform_set_hub_status(:hub_a, 'trial');
select results_eq($$select action, hub_name from platform_list_audit_logs() order by created_at, action$$,
                  $$values ('add_platform_admin'::text, null::text), ('remove_platform_admin'::text, null::text),
                           ('set_hub_status'::text, 'Hub A'::text)$$,
                  'platform-level and hub-level platform actions are listed together');
select results_eq(format($$select action from platform_list_audit_logs(%L)$$, :hub_a),
                  $$values ('set_hub_status'::text)$$,
                  'filtering by hub leaves out the platform-level rows');

-- ---------------------------------------------------------------------------
-- Job status (Lagos, UTC+1). At 12:00 local every job is due today; at 07:00
-- none of the 08:xx jobs is.
-- ---------------------------------------------------------------------------
select pg_temp.act_as_owner();
insert into hub_job_runs (hub_id, job, local_date, ran_at, result) values
  (:hub_a, 'check_due_reminders', :'today',     now(), '{}'),
  (:hub_a, 'risk_flags',          :'yesterday', now() - interval '1 day', '3 notified');
insert into hub_job_runs (hub_id, job, local_date, ran_at, error) values
  (:hub_a, 'graduation_sweep',    :'today',     now(), 'boom');
select pg_temp.act_as(:second, null);
select results_eq(format($$select job, state from platform_job_status(%L::timestamptz)
                    where job in ('check_due_reminders', 'risk_flags', 'graduation_sweep') order by job$$,
                         :'today' || 'T11:00:00Z'),
                  $$values ('check_due_reminders'::text, 'ok'::text), ('graduation_sweep', 'failed'),
                           ('risk_flags', 'missed')$$,
                  'ran today = ok, an error = failed, only yesterday''s run after today''s was due = missed');
select is((select state from platform_job_status((:'today' || 'T06:00:00Z')::timestamptz) where job = 'risk_flags'), 'ok',
          'before today''s run is due, yesterday''s run is enough');
select is((select count(*)::int from platform_list_job_runs(:hub_a, 30)), 3, 'a hub''s recent runs are listed');

select * from finish();
rollback;
