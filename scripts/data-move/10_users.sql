-- =============================================================================
-- 10_users.sql — users first, same ids. Keeps ids, emails and password hashes:
-- nobody resets a password and every user_id FK still matches.
-- Both projects must be on the same GoTrue version (check auth.schema_migrations)
-- so the column lists line up; the INSERT names columns from the NEW table.
-- =============================================================================
begin;

do $$
declare cols text;
begin
  -- columns present in both old and new auth.users (generated columns excluded)
  select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into cols
  from pg_attribute a
  where a.attrelid = 'auth.users'::regclass and a.attnum > 0 and not a.attisdropped
    and a.attgenerated = ''
    and exists (select 1 from pg_attribute o
                where o.attrelid = 'old_auth.users'::regclass and o.attname = a.attname);
  execute format('insert into auth.users (%1$s) select %1$s from old_auth.users
                  on conflict (id) do nothing', cols);

  select string_agg(quote_ident(a.attname), ', ' order by a.attnum) into cols
  from pg_attribute a
  where a.attrelid = 'auth.identities'::regclass and a.attnum > 0 and not a.attisdropped
    and a.attgenerated = ''
    and exists (select 1 from pg_attribute o
                where o.attrelid = 'old_auth.identities'::regclass and o.attname = a.attname);
  execute format('insert into auth.identities (%1$s) select %1$s from old_auth.identities
                  on conflict do nothing', cols);
end $$;

-- Old profiles had their own id; user_id is the auth user (unique). Old
-- profiles.organization_id becomes organization_members in the module that loads
-- organizations (it needs the organization rows first).
-- handle_new_user already made a bare profile (email + metadata name) for every
-- user inserted above, so the old values must overwrite it, not yield to it.
insert into public.profiles (user_id, full_name, email, phone, updated_at)
select p.user_id, p.full_name, p.email, p.phone, p.updated_at
from old_public.profiles p
on conflict (user_id) do update
  set full_name = excluded.full_name, email = excluded.email,
      phone = excluded.phone, updated_at = excluded.updated_at;

select (select count(*) from old_auth.users) as old_users,
       (select count(*) from auth.users)     as new_users;
commit;
