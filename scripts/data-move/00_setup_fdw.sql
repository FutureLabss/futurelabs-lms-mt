-- =============================================================================
-- 00_setup_fdw.sql — run on the NEW project. Attaches the OLD project read-only
-- as foreign schemas old_public and old_auth, so every later step is plain
-- INSERT ... SELECT and the whole move is repeatable (rehearse on staging x2).
--   psql "$NEW_DB_URL" -v old_host=... -v old_port=5432 -v old_db=postgres -v old_user=... -v old_pass=... -f 00_setup_fdw.sql
-- Use the OLD project's direct (port 5432) connection, not the pooler.
-- =============================================================================
create extension if not exists postgres_fdw;

drop server if exists old_lms cascade;
create server old_lms foreign data wrapper postgres_fdw
  options (host :'old_host', port :'old_port', dbname :'old_db', sslmode 'require',
           fetch_size '5000');
create user mapping for current_user server old_lms
  options (user :'old_user', password :'old_pass');

drop schema if exists old_public cascade;
drop schema if exists old_auth cascade;
create schema old_public;
create schema old_auth;
import foreign schema public from server old_lms into old_public;
import foreign schema auth limit to (users, identities) from server old_lms into old_auth;

-- Nobody but the migration role may touch these
revoke all on schema old_public, old_auth from public, anon, authenticated;
