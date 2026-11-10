-- =============================================================================
-- 70_storage.sql — after 60 reconciles. Storage paths now start with <hub_id>/
-- (migration 0014), and the app stores files as full public URLs of the OLD
-- project. This step:
--   1. finds every old-project storage URL in any text / jsonb column of public
--      (no hand-kept column list: evidence, receipts, submissions, photo field
--      values, lesson resources, branding - whatever holds one);
--   2. maps each file to the hub of the row that references it;
--   3. rewrites those URLs to the NEW project, <bucket>/<hub_id>/<old path>;
--   4. leaves the copy list in move.storage_map for 71_copy_storage.mjs
--      (run.sh exports it to CSV).
--   psql ... -v old_url=https://<old-ref>.supabase.co -v new_url=https://<new-ref>.supabase.co
-- Re-runnable: only values that still hold the old URL are touched.
-- =============================================================================
begin;
-- no updated_at bumps, no activity events or notifications for a URL rewrite
set local session_replication_role = replica;

select set_config('move.old_prefix', rtrim(:'old_url', '/') || '/storage/v1/object/public/', true),
       set_config('move.new_prefix', rtrim(:'new_url', '/') || '/storage/v1/object/public/', true);

create table if not exists move.storage_map (
  tbl text, col text, row_id uuid, hub_id uuid,
  bucket text, old_path text, new_path text
);
-- kept across runs: a second run finds nothing left to rewrite, so the map from
-- the first run is the copy list
create temp table storage_left (tbl text, col text, n bigint) on commit drop;

do $$
declare
  r record;
  _old text := current_setting('move.old_prefix');
  _new text := current_setting('move.new_prefix');
  -- <old prefix><bucket>/<path up to a quote, whitespace or the end>
  _re  text;
  n    bigint;
begin
  if _old = _new then
    raise exception 'old_url and new_url are the same project';
  end if;
  _re := regexp_replace(_old, '([.?*+^$()\[\]{}|\\])', '\\\1', 'g') || '([^/"\s]+)/([^"\s]+)';

  for r in
    select c.table_name as tbl, c.column_name as col, c.data_type
    from information_schema.columns c
    join information_schema.tables t using (table_schema, table_name)
    where c.table_schema = 'public' and t.table_type = 'BASE TABLE'
      and c.data_type in ('text', 'jsonb', 'character varying')
      and c.is_generated = 'NEVER'
      and exists (select 1 from information_schema.columns h
                  where h.table_schema = 'public' and h.table_name = c.table_name
                    and h.column_name = 'hub_id')
      and exists (select 1 from information_schema.columns i
                  where i.table_schema = 'public' and i.table_name = c.table_name
                    and i.column_name = case when c.table_name = 'hub_settings' then 'hub_id' else 'id' end)
  loop
    -- 2. the map: one row per (row, file)
    execute format($q$
      insert into move.storage_map (tbl, col, row_id, hub_id, bucket, old_path, new_path)
      select %1$L, %2$L, x.%3$I, x.hub_id, m[1], m[2], x.hub_id || '/' || m[2]
      from public.%1$I x, regexp_matches(x.%2$I::text, %4$L, 'g') m
      where x.%2$I::text like %5$L
    $q$, r.tbl, r.col, case when r.tbl = 'hub_settings' then 'hub_id' else 'id' end,
         _re, '%' || _old || '%');

    -- 3. the rewrite: <old>/<bucket>/<path>  ->  <new>/<bucket>/<hub_id>/<path>
    execute format($q$
      update public.%1$I x
      set %2$I = (regexp_replace(x.%2$I::text, %3$L, %4$L || '\1/' || x.hub_id || '/\2', 'g'))::%5$s
      where x.%2$I::text like %6$L
    $q$, r.tbl, r.col, _re, _new,
         case r.data_type when 'jsonb' then 'jsonb' else 'text' end, '%' || _old || '%');
    get diagnostics n = row_count;
    if n > 0 then raise notice 'rewrote % row(s) in %.%', n, r.tbl, r.col; end if;

    -- anything still naming the old project (a URL the pattern could not parse)
    execute format('select count(*) from public.%I where %I::text like %L', r.tbl, r.col, '%' || _old || '%') into n;
    if n > 0 then insert into storage_left values (r.tbl, r.col, n); end if;
  end loop;
end $$;

-- Must be empty: values that still point at the old project after the rewrite
select * from storage_left order by tbl, col;

-- What was found, per table and column
select tbl, col, count(*) as files, count(distinct hub_id) as hubs
from move.storage_map group by tbl, col order by tbl, col;

-- Buckets the new project does not have: these files would be copied nowhere
select distinct m.bucket as unknown_bucket, count(*) as files
from move.storage_map m
where not exists (select 1 from storage.buckets b where b.id = m.bucket)
group by m.bucket;

select case when exists (select 1 from storage_left) then 'STORAGE BLOCKED: old URLs remain (above)'
            when exists (select 1 from move.storage_map m
                         where not exists (select 1 from storage.buckets b where b.id = m.bucket))
                 then 'STORAGE BLOCKED: files in buckets the new project lacks (above)'
            else 'STORAGE MAPPED: ' || (select count(*) from move.storage_map) || ' file reference(s) on the copy list' end
       as storage_verdict;
commit;
