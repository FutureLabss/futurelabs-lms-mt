// /platform/audit: what platform admins did, across every hub
// (platform_list_audit_logs, 0018). A hub's own activity stays on its /admin/audit-logs.
import { useState } from 'react';
import { useQuery } from '@tanstack/react-query';
import { untypedRpc } from '@/lib/untypedRpc';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTable } from '@/components/shared/DataTable';
import { Badge } from '@/components/ui/badge';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Loader2 } from 'lucide-react';
import { formatDate } from '@/lib/hubFormat';

interface AuditRow {
  id: string;
  hub_id: string | null;
  hub_name: string | null;
  user_email: string | null;
  action: string;
  entity_type: string;
  details: Record<string, unknown> | null;
  created_at: string;
}

// Keys already shown in their own column, or ids nobody reads.
const HIDDEN_DETAILS = new Set(['hub_id', 'target_user_id']);

const describe = (d: AuditRow['details']) =>
  d ? Object.entries(d).filter(([k]) => !HIDDEN_DETAILS.has(k))
        .map(([k, v]) => `${k.replace(/_/g, ' ')}: ${Array.isArray(v) ? v.join(', ') : String(v)}`).join(' · ')
    : '';

export default function PlatformAuditPage() {
  const [hubId, setHubId] = useState('all');

  const { data: hubs = [] } = useQuery({
    queryKey: ['platform-hubs'],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_list_hubs');
      if (error) throw error;
      return (data ?? []) as Array<{ hub_id: string; name: string }>;
    },
  });

  const { data: rows = [], isLoading } = useQuery({
    queryKey: ['platform-audit', hubId],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_list_audit_logs',
        { p_hub_id: hubId === 'all' ? null : hubId, p_limit: 500 });
      if (error) throw error;
      return (data ?? []) as AuditRow[];
    },
  });

  const columns = [
    { key: 'created_at', header: 'When', render: (r: AuditRow) => formatDate(r.created_at, { dateStyle: 'medium', timeStyle: 'short' }) },
    { key: 'user_email', header: 'By', render: (r: AuditRow) => (
      <span className="text-sm">{r.user_email ?? <span className="italic text-muted-foreground">system</span>}</span>
    ) },
    { key: 'action', header: 'Action', render: (r: AuditRow) => (
      <span className="font-medium capitalize">{r.action.replace(/_/g, ' ')}</span>
    ) },
    { key: 'hub_name', header: 'Hub', render: (r: AuditRow) => (
      r.hub_name ?? <Badge variant="outline">Platform</Badge>
    ) },
    { key: 'details', header: 'Details', searchable: false, exportValue: (r: AuditRow) => describe(r.details),
      render: (r: AuditRow) => <span className="block max-w-[360px] truncate text-xs text-muted-foreground" title={describe(r.details)}>{describe(r.details) || '—'}</span> },
  ];

  return (
    <div>
      <PageHeader
        title="Audit log"
        description="Platform actions: hubs created, configured or suspended, owner invitations, hub secrets, impersonation and platform admin changes."
        actions={
          <Select value={hubId} onValueChange={setHubId}>
            <SelectTrigger className="w-[220px]"><SelectValue /></SelectTrigger>
            <SelectContent>
              <SelectItem value="all">All hubs and platform</SelectItem>
              {hubs.map((h) => <SelectItem key={h.hub_id} value={h.hub_id}>{h.name}</SelectItem>)}
            </SelectContent>
          </Select>
        }
      />
      {isLoading
        ? <div className="flex justify-center py-20"><Loader2 className="h-7 w-7 animate-spin text-primary" /></div>
        : <DataTable columns={columns} data={rows} searchable exportable exportFilename="platform-audit" emptyMessage="Nothing recorded yet" />}
    </div>
  );
}
