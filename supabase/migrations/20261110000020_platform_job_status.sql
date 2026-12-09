-- =============================================================================
-- 20261110000020_platform_job_status.sql
-- Did last night's jobs run in every hub? (/platform/jobs)
--
-- * platform_job_status: one row per open hub and daily job. The job list and
--   local start times mirror run_hub_daily_jobs (0015) and the Edge Functions
--   that claim hub_job_runs (check-due-reminders, send-recurring-reminders,
--   superadmin-daily-brief): add a job there, add it here.
--   state: ok / failed (latest run recorded an error) / missed (no run for the
--   day it was due: today once start + 2h has passed in the hub's zone, else
--   yesterday) / waiting (hub opened after that day).
-- * platform_list_job_runs: recent runs of one hub, newest first.
-- =============================================================================

create or replace function public.platform_job_status(p_now timestamptz default now())
returns table (hub_id uuid, hub_name text, hub_slug text, job text, starts_at time,
               last_local_date date, last_ran_at timestamptz, last_result text, last_error text, state text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  return query
  with jobs (job, starts_at) as (
    values ('graduation_sweep', time '04:00'), ('owner_daily_brief', time '07:00'),
           ('check_due_reminders', time '08:00'), ('send_recurring_reminders', time '08:00'),
           ('cohort_setup_reminder', time '08:15'), ('risk_flags', time '08:30'),
           ('detect_dropouts', time '08:45')
  ), grid as (
    select h.id, h.name, h.slug, h.created_at, s.time_zone, j.job, j.starts_at,
           (p_now at time zone s.time_zone) as local_now
    from hubs h
    join hub_settings s on s.hub_id = h.id
    cross join jobs j
    where h.status in ('trial', 'active')
  ), expected as (
    select g.*,
           case when g.local_now::time >= g.starts_at + interval '2 hours'
                then g.local_now::date else g.local_now::date - 1 end as due_date
    from grid g
  )
  select e.id, e.name, e.slug, e.job, e.starts_at,
         r.local_date, r.ran_at, r.result, r.error,
         case when r.error is not null                                   then 'failed'
              when r.local_date >= e.due_date                            then 'ok'
              when (e.created_at at time zone e.time_zone)::date >= e.due_date then 'waiting'
              else 'missed' end
  from expected e
  left join lateral (
    select jr.local_date, jr.ran_at, jr.result, jr.error
    from hub_job_runs jr
    where jr.hub_id = e.id and jr.job = e.job
    order by jr.local_date desc
    limit 1
  ) r on true
  order by e.name, e.starts_at, e.job;
end $$;

create or replace function public.platform_list_job_runs(p_hub_id uuid, p_days integer default 14)
returns table (job text, local_date date, ran_at timestamptz, result text, error text)
language plpgsql stable security definer set search_path = public as $$
begin
  if not is_platform_admin() then raise exception 'Platform admins only'; end if;
  return query
  select jr.job, jr.local_date, jr.ran_at, jr.result, jr.error
  from hub_job_runs jr
  where jr.hub_id = p_hub_id
    and jr.local_date >= current_date - least(greatest(p_days, 1), 90)
  order by jr.local_date desc, jr.ran_at desc;
end $$;

revoke execute on function public.platform_job_status(timestamptz)        from public, anon;
revoke execute on function public.platform_list_job_runs(uuid, integer)   from public, anon;
grant  execute on function public.platform_job_status(timestamptz)        to authenticated;
grant  execute on function public.platform_list_job_runs(uuid, integer)   to authenticated;
