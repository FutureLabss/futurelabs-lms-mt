// /platform/jobs: did each hub's daily jobs run? platform_job_status (0020) works
// out, in each hub's own time zone, which day a job should last have run for.
import { useMemo, useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { untypedRpc } from '@/lib/untypedRpc';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTable } from '@/components/shared/DataTable';
import { Badge } from '@/components/ui/badge';
import { Button } from '@/components/ui/button';
import { Switch } from '@/components/ui/switch';
import { Label } from '@/components/ui/label';
import { Dialog, DialogContent, DialogDescription, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Loader2, RefreshCw } from 'lucide-react';
import { formatDate } from '@/lib/hubFormat';

const STATUS_COLOURS: Record<string, string> = {
  ok:      'bg-success/15 text-success border-success/30',
  failed:  'bg-destructive/15 text-destructive border-destructive/30',
  missed:  'bg-warning/15 text-warning border-warning/30',
  waiting: 'bg-muted text-muted-foreground',
};

const JOB_LABELS: Record<string, string> = {
  graduation_sweep: 'Graduation sweep',
  owner_daily_brief: 'Owner daily brief',
  check_due_reminders: 'Payment reminders',
  send_recurring_reminders: 'Recurring reminders',
  cohort_setup_reminder: 'Cohort setup reminder',
  risk_flags: 'Student risk flags',
  detect_dropouts: 'Dropout detection',
};

interface JobStatus {
  hub_id: string;
  hub_name: string;
  hub_slug: string;
  job: string;
  starts_at: string;
  last_local_date: string | null;
  last_ran_at: string | null;
  last_result: string | null;
  last_error: string | null;
  state: 'ok' | 'failed' | 'missed' | 'waiting';
}

interface JobRun { job: string; local_date: string; ran_at: string; result: string | null; error: string | null }

// local_date is a calendar day with no zone: format it as that day, not as UTC midnight shifted.
const day = (d: string) => new Intl.DateTimeFormat(undefined, { dateStyle: 'medium', timeZone: 'UTC' }).format(new Date(d));

export default function PlatformJobsPage() {
  const [problemsOnly, setProblemsOnly] = useState(false);
  const [historyHub, setHistoryHub] = useState<{ id: string; name: string } | null>(null);

  const { data: rows = [], isLoading, isFetching, refetch } = useQuery({
    queryKey: ['platform-job-status'],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_job_status');
      if (error) throw error;
      return (data ?? []) as JobStatus[];
    },
  });

  const counts = useMemo(() => rows.reduce<Record<string, number>>((a, r) => ({ ...a, [r.state]: (a[r.state] ?? 0) + 1 }), {}), [rows]);
  const shown = problemsOnly ? rows.filter((r) => r.state === 'failed' || r.state === 'missed') : rows;

  const columns = [
    { key: 'hub_name', header: 'Hub', render: (r: JobStatus) => (
      <button className="font-medium hover:text-primary" onClick={() => setHistoryHub({ id: r.hub_id, name: r.hub_name })}>
        {r.hub_name}
      </button>
    ) },
    { key: 'job', header: 'Job', render: (r: JobStatus) => (
      <div>
        <p className="text-sm">{JOB_LABELS[r.job] ?? r.job}</p>
        <p className="text-xs text-muted-foreground">from {r.starts_at.slice(0, 5)} hub time</p>
      </div>
    ) },
    { key: 'state', header: 'Status', render: (r: JobStatus) => (
      <Badge variant="outline" className={`capitalize ${STATUS_COLOURS[r.state]}`}>{r.state}</Badge>
    ) },
    { key: 'last_local_date', header: 'Last run', render: (r: JobStatus) => (
      r.last_ran_at
        ? <span className="text-sm">{day(r.last_local_date!)} <span className="text-xs text-muted-foreground">({formatDate(r.last_ran_at, { timeStyle: 'short' })})</span></span>
        : <span className="text-sm text-muted-foreground">Never</span>
    ) },
    { key: 'last_result', header: 'Result', render: (r: JobStatus) => (
      r.last_error
        ? <span className="text-xs text-destructive break-words">{r.last_error}</span>
        : <span className="text-xs text-muted-foreground">{r.last_result ?? '—'}</span>
    ) },
  ];

  return (
    <div>
      <PageHeader
        title="Scheduled jobs"
        description="Each hub's daily jobs, in its own time zone. Missed means no run for the day it was due (start time plus two hours)."
        actions={<Button variant="outline" onClick={() => refetch()} disabled={isFetching}>
          <RefreshCw className={`mr-2 h-4 w-4 ${isFetching ? 'animate-spin' : ''}`} />Refresh
        </Button>}
      />
      <div className="mb-4 flex flex-wrap items-center gap-2">
        {(['ok', 'failed', 'missed', 'waiting'] as const).map((s) => (
          <Badge key={s} variant="outline" className={`capitalize ${STATUS_COLOURS[s]}`}>{s}: {counts[s] ?? 0}</Badge>
        ))}
        <div className="ml-auto flex items-center gap-2">
          <Switch id="problems-only" checked={problemsOnly} onCheckedChange={setProblemsOnly} />
          <Label htmlFor="problems-only">Problems only</Label>
        </div>
      </div>
      {(counts.missed ?? 0) === rows.length && rows.length > 0 && (
        <p className="mb-4 rounded-lg border border-warning/30 bg-warning/10 p-3 text-sm">
          Every job is missed in every hub: the scheduler is probably not running. Check that the Vault
          secrets <code>project_url</code> and <code>crm_cron_secret</code> exist and that pg_cron is enabled.
        </p>
      )}
      {isLoading
        ? <div className="flex justify-center py-20"><Loader2 className="h-7 w-7 animate-spin text-primary" /></div>
        : <DataTable columns={columns} data={shown} searchable emptyMessage={problemsOnly ? 'No problems' : 'No open hubs'} />}

      {historyHub && <RunHistoryDialog hub={historyHub} onClose={() => setHistoryHub(null)} />}
    </div>
  );
}

function RunHistoryDialog({ hub, onClose }: { hub: { id: string; name: string }; onClose: () => void }) {
  const { data: runs = [], isLoading } = useQuery({
    queryKey: ['platform-job-runs', hub.id],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_list_job_runs', { p_hub_id: hub.id, p_days: 14 });
      if (error) throw error;
      return (data ?? []) as JobRun[];
    },
  });

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-w-2xl">
        <DialogHeader>
          <DialogTitle>{hub.name}: last 14 days</DialogTitle>
          <DialogDescription>Every recorded run, newest first.</DialogDescription>
        </DialogHeader>
        {isLoading
          ? <div className="flex justify-center py-10"><Loader2 className="h-6 w-6 animate-spin text-primary" /></div>
          : runs.length === 0
            ? <p className="py-6 text-center text-sm text-muted-foreground">No runs recorded.</p>
            : (
              <div className="max-h-[60vh] overflow-y-auto divide-y">
                {runs.map((r) => (
                  <div key={`${r.job}-${r.local_date}`} className="flex items-start justify-between gap-4 py-2 text-sm">
                    <div>
                      <p>{JOB_LABELS[r.job] ?? r.job}</p>
                      <p className="text-xs text-muted-foreground">{day(r.local_date)}</p>
                    </div>
                    {r.error
                      ? <span className="max-w-[60%] text-right text-xs text-destructive break-words">{r.error}</span>
                      : <span className="text-xs text-muted-foreground">{r.result ?? 'running'}</span>}
                  </div>
                ))}
              </div>
            )}
      </DialogContent>
    </Dialog>
  );
}
