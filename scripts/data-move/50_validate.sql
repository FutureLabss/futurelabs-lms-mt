-- =============================================================================
-- 50_validate.sql — run with triggers back on, after every module load.
-- Generic: reads the catalogue, so it covers every table without edits.
-- Any row returned = stop and fix before loading the next module.
-- An FK whose parent table is not loaded yet (not in move.loaded, e.g.
-- enrollments.cohort_id before the classrooms module) is checked by a later run;
-- after the last module every parent is loaded and every FK is checked.
-- =============================================================================
create temp table if not exists v_problems (check_name text, tbl text, detail text, n bigint);
truncate v_problems;

do $$
declare
  r record;
  n bigint;
begin
  -- 1. no null hub_id anywhere
  for r in
    select c.relname from pg_class c
    join pg_namespace s on s.oid = c.relnamespace and s.nspname = 'public'
    join pg_attribute a on a.attrelid = c.oid and a.attname = 'hub_id'
    where c.relkind = 'r'
  loop
    execute format('select count(*) from public.%I where hub_id is null', r.relname) into n;
    if n > 0 then insert into v_problems values ('null hub_id', r.relname, null, n); end if;
  end loop;

  -- 2. every FK re-checked by anti-join (replica mode skipped them).
  --    Composite FKs (hub_id, x) -> parent (hub_id, id) also prove "same hub as parent".
  for r in
    select con.conname, cl.relname as child, pl.relname as parent,
           array_agg(ca.attname order by k.ord) as ccols,
           array_agg(pa.attname order by k.ord) as pcols
    from pg_constraint con
    join pg_class cl on cl.oid = con.conrelid
    join pg_class pl on pl.oid = con.confrelid
    join pg_namespace s on s.oid = cl.relnamespace and s.nspname = 'public'
    cross join lateral unnest(con.conkey, con.confkey) with ordinality k(c, p, ord)
    join pg_attribute ca on ca.attrelid = con.conrelid  and ca.attnum = k.c
    join pg_attribute pa on pa.attrelid = con.confrelid and pa.attnum = k.p
    where con.contype = 'f'
      and (pl.relnamespace <> 'public'::regnamespace
           or exists (select 1 from move.loaded l where l.tbl = pl.relname))
    group by con.conname, cl.relname, pl.relname, pl.relnamespace
  loop
    execute format(
      'select count(*) from public.%I c where %s and not exists
         (select 1 from %s p where %s)',
      r.child,
      (select string_agg(format('c.%I is not null', x), ' and ') from unnest(r.ccols) x),
      case when r.parent = 'users' then 'auth.users' else format('public.%I', r.parent) end,
      (select string_agg(format('p.%I = c.%I', pc, cc), ' and ')
       from unnest(r.pcols, r.ccols) u(pc, cc))
    ) into n;
    if n > 0 then
      insert into v_problems values ('broken FK', r.child, r.conname || ' -> ' || r.parent, n);
    end if;
  end loop;
end $$;

select * from v_problems order by check_name, tbl;
select case when count(*) = 0 then 'VALID' else 'INVALID: fix the rows above' end as result
from v_problems;
