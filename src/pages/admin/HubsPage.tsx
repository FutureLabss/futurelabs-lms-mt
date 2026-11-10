// /platform/hubs on the root domain (RequirePlatformAdmin): open a hub, invite its
// owner, set its status, and fill in the settings and secrets it runs on.
// Everything goes through the platform_* RPCs (0017) and the hub-secrets function.
import { useMemo, useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { supabase } from '@/lib/supabase';
import { untypedRpc } from '@/lib/untypedRpc';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTable } from '@/components/shared/DataTable';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Badge } from '@/components/ui/badge';
import { Switch } from '@/components/ui/switch';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { Select, SelectContent, SelectItem, SelectTrigger, SelectValue } from '@/components/ui/select';
import { Tabs, TabsContent, TabsList, TabsTrigger } from '@/components/ui/tabs';
import { toast } from 'sonner';
import { ExternalLink, KeyRound, Loader2, Mail, Plus, Settings } from 'lucide-react';
import { hubUrl, rootDomain, RESERVED_SUBDOMAINS } from '@/hubs/resolveHub';
import { formatDate } from '@/lib/hubFormat';

const STATUS_COLOURS: Record<string, string> = {
  active:    'bg-success/15 text-success border-success/30',
  trial:     'bg-blue-500/15 text-blue-600 border-blue-500/30',
  suspended: 'bg-destructive/15 text-destructive border-destructive/30',
};

interface PlatformHub {
  hub_id: string;
  slug: string;
  name: string;
  status: 'trial' | 'active' | 'suspended';
  created_at: string;
  currency: string;
  locale: string;
  time_zone: string;
  branding: { name?: string; contact_email?: string; primary_color?: string; logo_path?: string };
  payment_bank: { bank: string; account_name: string; account_number: string } | null;
  email_from: string | null;
  certificate_template: { signatory_name?: string; signatory_title?: string; signature_path?: string; logo_path?: string };
  invoice_prefix: string;
  bank_reconciliation_enabled: boolean;
  owners: string[] | null;
  members: number;
  pending_invitations: Array<{ id: string; email: string; role: string; token: string; expires_at: string }>;
}

const SLUG_RE = /^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$/;
const TIME_ZONES: string[] = (() => {
  try { return (Intl as unknown as { supportedValuesOf: (k: string) => string[] }).supportedValuesOf('timeZone'); }
  catch { return []; }
})();

async function sendInvite(token: string) {
  const { error } = await supabase.functions.invoke('send-hub-invite', { body: { token } });
  if (error) throw error;
}

export default function HubsPage() {
  const queryClient = useQueryClient();
  const [createOpen, setCreateOpen] = useState(false);
  const [settingsHub, setSettingsHub] = useState<PlatformHub | null>(null);
  const [inviteHub, setInviteHub] = useState<PlatformHub | null>(null);

  const { data: hubs = [], isLoading } = useQuery({
    queryKey: ['platform-hubs'],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_list_hubs');
      if (error) throw error;
      return (data ?? []) as PlatformHub[];
    },
  });
  const refetch = () => queryClient.invalidateQueries({ queryKey: ['platform-hubs'] });

  const setStatus = async (hub: PlatformHub, status: string) => {
    const { error } = await untypedRpc('platform_set_hub_status', { p_hub_id: hub.hub_id, p_status: status });
    if (error) return toast.error(error.message);
    toast.success(`${hub.name} is now ${status}`);
    refetch();
  };

  const columns = [
    { key: 'name', header: 'Hub', render: (h: PlatformHub) => (
      <div>
        <p className="font-medium">{h.name}</p>
        <a href={hubUrl(h.slug, '/')} target="_blank" rel="noreferrer"
           className="inline-flex items-center gap-1 text-xs text-muted-foreground hover:text-primary">
          {h.slug}.{rootDomain()} <ExternalLink className="h-3 w-3" />
        </a>
      </div>
    ) },
    { key: 'status', header: 'Status', render: (h: PlatformHub) => (
      <Select value={h.status} onValueChange={(v) => setStatus(h, v)}>
        <SelectTrigger className={`h-7 w-[120px] border ${STATUS_COLOURS[h.status]}`}><SelectValue /></SelectTrigger>
        <SelectContent>
          <SelectItem value="trial">Trial</SelectItem>
          <SelectItem value="active">Active</SelectItem>
          <SelectItem value="suspended">Suspended</SelectItem>
        </SelectContent>
      </Select>
    ), exportable: false },
    { key: 'owners', header: 'Owner', render: (h: PlatformHub) => (
      h.owners?.length
        ? <span className="text-sm">{h.owners.join(', ')}</span>
        : h.pending_invitations.length
          ? <span className="text-sm text-muted-foreground">Invited: {h.pending_invitations[0].email}</span>
          : <span className="text-sm text-destructive">No owner</span>
    ) },
    { key: 'members', header: 'Members' },
    { key: 'currency', header: 'Locale', render: (h: PlatformHub) => (
      <span className="text-xs text-muted-foreground">{h.currency} · {h.locale} · {h.time_zone}</span>
    ) },
    { key: 'bank_reconciliation_enabled', header: 'Bank recon', render: (h: PlatformHub) => (
      <Badge variant="outline" className={h.bank_reconciliation_enabled ? STATUS_COLOURS.active : ''}>
        {h.bank_reconciliation_enabled ? 'On' : 'Off'}
      </Badge>
    ) },
    { key: 'actions', header: '', exportable: false, render: (h: PlatformHub) => (
      <div className="flex justify-end gap-1">
        <Button size="sm" variant="ghost" onClick={() => setInviteHub(h)} title="Invite an owner"><Mail className="h-4 w-4" /></Button>
        <Button size="sm" variant="ghost" onClick={() => setSettingsHub(h)} title="Settings"><Settings className="h-4 w-4" /></Button>
      </div>
    ) },
  ];

  return (
    <div className="mx-auto max-w-6xl space-y-6 p-4 sm:p-6">
      <PageHeader
        title="Hubs"
        description="Every school on the platform. A new hub starts as a trial with an owner invitation."
        actions={<Button onClick={() => setCreateOpen(true)}><Plus className="mr-2 h-4 w-4" />New hub</Button>}
      />
      {isLoading
        ? <div className="flex justify-center py-20"><Loader2 className="h-7 w-7 animate-spin text-primary" /></div>
        : <DataTable columns={columns} data={hubs} searchable emptyMessage="No hubs yet" />}

      <CreateHubDialog open={createOpen} onClose={() => setCreateOpen(false)} onCreated={refetch} />
      {inviteHub && <InviteOwnerDialog hub={inviteHub} onClose={() => setInviteHub(null)} onSent={refetch} />}
      {settingsHub && <HubSettingsDialog hub={settingsHub} onClose={() => setSettingsHub(null)} onSaved={refetch} />}
    </div>
  );
}

function CreateHubDialog({ open, onClose, onCreated }: { open: boolean; onClose: () => void; onCreated: () => void }) {
  const empty = { name: '', slug: '', owner_email: '', currency: '', locale: '', time_zone: '', status: 'trial' };
  const [form, setForm] = useState(empty);
  const [slugEdited, setSlugEdited] = useState(false);
  const [saving, setSaving] = useState(false);
  const set = (k: keyof typeof empty, v: string) => setForm((f) => ({ ...f, [k]: v }));

  const slugProblem = !form.slug ? null
    : !SLUG_RE.test(form.slug) ? '3–50 lowercase letters, digits or dashes'
    : (RESERVED_SUBDOMAINS as readonly string[]).includes(form.slug) ? 'That address is reserved'
    : null;

  const submit = async () => {
    if (!form.name.trim() || !form.slug || slugProblem || !form.owner_email.trim()
        || !/^[A-Za-z]{3}$/.test(form.currency) || !form.locale.trim() || !form.time_zone) {
      return toast.error('Fill in every field');
    }
    setSaving(true);
    try {
      const { data, error } = await untypedRpc('platform_create_hub', {
        p_slug: form.slug, p_name: form.name, p_owner_email: form.owner_email,
        p_currency: form.currency, p_locale: form.locale.trim(), p_time_zone: form.time_zone, p_status: form.status,
      });
      if (error) throw error;
      const created = data as { token: string; slug: string };
      try {
        await sendInvite(created.token);
        toast.success(`${form.name} created; the owner invitation is on its way`);
      } catch (e) {
        toast.error(`${form.name} created, but the invitation email failed: ${(e as Error).message}. Resend it from the list.`);
      }
      setForm(empty); setSlugEdited(false);
      onCreated(); onClose();
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setSaving(false);
    }
  };

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-w-lg">
        <DialogHeader>
          <DialogTitle>New hub</DialogTitle>
          <DialogDescription>Creates the hub and its settings and emails the owner an invitation.</DialogDescription>
        </DialogHeader>
        <div className="grid gap-4">
          <div>
            <Label htmlFor="hub-name">Name</Label>
            <Input id="hub-name" className="mt-1.5" value={form.name} onChange={(e) => {
              set('name', e.target.value);
              if (!slugEdited) set('slug', e.target.value.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '').slice(0, 50));
            }} />
          </div>
          <div>
            <Label htmlFor="hub-slug">Address</Label>
            <div className="mt-1.5 flex items-center gap-2">
              <Input id="hub-slug" value={form.slug} onChange={(e) => { setSlugEdited(true); set('slug', e.target.value.toLowerCase()); }} />
              <span className="whitespace-nowrap text-sm text-muted-foreground">.{rootDomain()}</span>
            </div>
            {slugProblem && <p className="mt-1 text-xs text-destructive">{slugProblem}</p>}
          </div>
          <div>
            <Label htmlFor="hub-owner">Owner's email</Label>
            <Input id="hub-owner" type="email" className="mt-1.5" value={form.owner_email} onChange={(e) => set('owner_email', e.target.value)} />
          </div>
          <div className="grid grid-cols-3 gap-3">
            <div>
              <Label htmlFor="hub-currency">Currency</Label>
              <Input id="hub-currency" className="mt-1.5 uppercase" maxLength={3} placeholder="e.g. KES"
                     value={form.currency} onChange={(e) => set('currency', e.target.value.toUpperCase())} />
            </div>
            <div>
              <Label htmlFor="hub-locale">Locale</Label>
              <Input id="hub-locale" className="mt-1.5" placeholder="e.g. en-KE" value={form.locale} onChange={(e) => set('locale', e.target.value)} />
            </div>
            <div>
              <Label htmlFor="hub-status">Status</Label>
              <Select value={form.status} onValueChange={(v) => set('status', v)}>
                <SelectTrigger id="hub-status" className="mt-1.5"><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="trial">Trial</SelectItem>
                  <SelectItem value="active">Active</SelectItem>
                </SelectContent>
              </Select>
            </div>
          </div>
          <div>
            <Label htmlFor="hub-tz">Time zone</Label>
            <Input id="hub-tz" className="mt-1.5" list="hub-tz-list" placeholder="e.g. Africa/Nairobi"
                   value={form.time_zone} onChange={(e) => set('time_zone', e.target.value)} />
            <datalist id="hub-tz-list">{TIME_ZONES.map((z) => <option key={z} value={z} />)}</datalist>
          </div>
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button onClick={submit} disabled={saving}>{saving && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Create hub</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function InviteOwnerDialog({ hub, onClose, onSent }: { hub: PlatformHub; onClose: () => void; onSent: () => void }) {
  const [email, setEmail] = useState('');
  const [busy, setBusy] = useState<string | null>(null);

  const invite = async () => {
    if (!email.trim()) return toast.error('Email required');
    setBusy('new');
    try {
      const { data: token, error } = await untypedRpc('platform_invite_owner', { p_hub_id: hub.hub_id, p_email: email });
      if (error) throw error;
      await sendInvite(token as string);
      toast.success(`Invitation sent to ${email.trim()}`);
      setEmail(''); onSent(); onClose();
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setBusy(null);
    }
  };

  const resend = async (inv: PlatformHub['pending_invitations'][number]) => {
    setBusy(inv.id);
    try {
      await sendInvite(inv.token);
      toast.success(`Invitation re-sent to ${inv.email}`);
    } catch (e) {
      toast.error((e as Error).message);
    } finally {
      setBusy(null);
    }
  };

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>Invite an owner to {hub.name}</DialogTitle>
          <DialogDescription>The owner runs the hub: admins, payroll, money settings.</DialogDescription>
        </DialogHeader>
        {hub.pending_invitations.length > 0 && (
          <div className="space-y-2">
            <p className="text-sm font-medium">Waiting to be accepted</p>
            {hub.pending_invitations.map((inv) => (
              <div key={inv.id} className="flex items-center justify-between rounded-md border border-border px-3 py-2 text-sm">
                <span>{inv.email} <span className="text-muted-foreground">· {inv.role} · expires {formatDate(inv.expires_at)}</span></span>
                <Button size="sm" variant="ghost" disabled={busy !== null} onClick={() => resend(inv)}>
                  {busy === inv.id ? <Loader2 className="h-4 w-4 animate-spin" /> : 'Resend'}
                </Button>
              </div>
            ))}
          </div>
        )}
        <div>
          <Label htmlFor="owner-email">Email</Label>
          <Input id="owner-email" type="email" className="mt-1.5" value={email} onChange={(e) => setEmail(e.target.value)} />
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Close</Button>
          <Button onClick={invite} disabled={busy !== null}>{busy === 'new' && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Send invitation</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

const SECRET_LABELS: Record<string, string> = {
  paystack_secret_key: 'Paystack secret key',
  twilio_account_sid: 'Twilio account SID',
  twilio_auth_token: 'Twilio auth token',
  twilio_whatsapp_number: 'Twilio WhatsApp number (whatsapp:+…)',
  resend_webhook_secret: 'Resend webhook signing secret',
};

function HubSettingsDialog({ hub, onClose, onSaved }: { hub: PlatformHub; onClose: () => void; onSaved: () => void }) {
  const [f, setF] = useState(() => ({
    name: hub.name,
    brand_name: hub.branding?.name ?? '',
    contact_email: hub.branding?.contact_email ?? '',
    primary_color: hub.branding?.primary_color ?? '',
    logo_path: hub.branding?.logo_path ?? '',
    currency: hub.currency, locale: hub.locale, time_zone: hub.time_zone,
    bank: hub.payment_bank?.bank ?? '', account_name: hub.payment_bank?.account_name ?? '', account_number: hub.payment_bank?.account_number ?? '',
    email_from: hub.email_from ?? '',
    invoice_prefix: hub.invoice_prefix,
    signatory_name: hub.certificate_template?.signatory_name ?? '',
    signatory_title: hub.certificate_template?.signatory_title ?? '',
    signature_path: hub.certificate_template?.signature_path ?? '',
    bank_reconciliation_enabled: hub.bank_reconciliation_enabled,
  }));
  const [saving, setSaving] = useState(false);
  const set = (k: keyof typeof f, v: string | boolean) => setF((p) => ({ ...p, [k]: v }));

  const save = async () => {
    const bankParts = [f.bank, f.account_name, f.account_number].map((s) => s.trim());
    if (bankParts.some(Boolean) && !bankParts.every(Boolean)) return toast.error('Bank details need the bank, account name and number');
    const clean = (o: Record<string, string>) => Object.fromEntries(Object.entries(o).map(([k, v]) => [k, v.trim()]).filter(([, v]) => v));
    setSaving(true);
    const { error } = await untypedRpc('platform_update_hub_settings', {
      p_hub_id: hub.hub_id,
      p_patch: {
        name: f.name,
        branding: { ...hub.branding, ...clean({ name: f.brand_name, contact_email: f.contact_email, primary_color: f.primary_color, logo_path: f.logo_path }) },
        currency: f.currency, locale: f.locale, time_zone: f.time_zone,
        payment_bank: bankParts.every(Boolean) ? { bank: bankParts[0], account_name: bankParts[1], account_number: bankParts[2] } : null,
        email_from: f.email_from,
        invoice_prefix: f.invoice_prefix,
        certificate_template: { ...hub.certificate_template, ...clean({ signatory_name: f.signatory_name, signatory_title: f.signatory_title, signature_path: f.signature_path }) },
        bank_reconciliation_enabled: f.bank_reconciliation_enabled,
      },
    });
    setSaving(false);
    if (error) return toast.error(error.message);
    toast.success(`${f.name} saved`);
    onSaved(); onClose();
  };

  const field = (k: keyof typeof f, label: string, placeholder?: string) => (
    <div>
      <Label htmlFor={`s-${k}`}>{label}</Label>
      <Input id={`s-${k}`} className="mt-1.5" placeholder={placeholder} value={f[k] as string} onChange={(e) => set(k, e.target.value)} />
    </div>
  );

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto">
        <DialogHeader>
          <DialogTitle>{hub.name} settings</DialogTitle>
          <DialogDescription>Owners can change most of these later from inside their hub.</DialogDescription>
        </DialogHeader>
        <Tabs defaultValue="brand">
          <TabsList>
            <TabsTrigger value="brand">Brand</TabsTrigger>
            <TabsTrigger value="money">Money</TabsTrigger>
            <TabsTrigger value="certificate">Certificate</TabsTrigger>
            <TabsTrigger value="secrets">Secrets</TabsTrigger>
          </TabsList>
          <TabsContent value="brand" className="grid gap-3 pt-3 sm:grid-cols-2">
            {field('name', 'Hub name')}
            {field('brand_name', 'Name shown to students', hub.name)}
            {field('contact_email', 'Contact / reply-to email')}
            {field('email_from', 'Email sender', 'Name <hello@school.example>')}
            {field('primary_color', 'Brand colour', '#334155')}
            {field('logo_path', 'Logo', '<hub id>/logo.svg or https://…')}
            {field('locale', 'Locale', 'en-KE')}
            {field('time_zone', 'Time zone', 'Africa/Nairobi')}
          </TabsContent>
          <TabsContent value="money" className="grid gap-3 pt-3 sm:grid-cols-2">
            {field('currency', 'Currency', 'KES')}
            {field('invoice_prefix', 'Invoice number prefix', 'INV-')}
            {field('bank', 'Bank (for transfers)')}
            {field('account_name', 'Account name')}
            {field('account_number', 'Account number')}
            <div className="flex items-center justify-between rounded-md border border-border p-3 sm:col-span-2">
              <div>
                <p className="text-sm font-medium">Bank reconciliation</p>
                <p className="text-xs text-muted-foreground">Statement import and matching payments to bank credits. Only platform admins can change this.</p>
              </div>
              <Switch checked={f.bank_reconciliation_enabled} onCheckedChange={(v) => set('bank_reconciliation_enabled', v)} />
            </div>
          </TabsContent>
          <TabsContent value="certificate" className="grid gap-3 pt-3 sm:grid-cols-2">
            {field('signatory_name', 'Signatory name')}
            {field('signatory_title', 'Signatory title')}
            {field('signature_path', 'Signature image', '<hub id>/signature.png')}
          </TabsContent>
          <TabsContent value="secrets" className="pt-3">
            <HubSecrets hubId={hub.hub_id} />
          </TabsContent>
        </Tabs>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button onClick={save} disabled={saving}>{saving && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Save</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

// Values go straight to Vault through the hub-secrets function and are never read back.
function HubSecrets({ hubId }: { hubId: string }) {
  const headers = useMemo(() => ({ 'x-hub-id': hubId }), [hubId]);
  const [values, setValues] = useState<Record<string, string>>({});
  const [busy, setBusy] = useState<string | null>(null);
  const { data, refetch, isLoading } = useQuery({
    queryKey: ['hub-secrets', hubId],
    queryFn: async () => {
      const { data, error } = await supabase.functions.invoke('hub-secrets', { method: 'GET', headers });
      if (error) throw error;
      return data as { names: string[]; set: string[] };
    },
  });

  const save = async (name: string, value: string) => {
    setBusy(name);
    const { error } = await supabase.functions.invoke('hub-secrets', { body: { name, value }, headers });
    setBusy(null);
    if (error) return toast.error(error.message);
    toast.success(value ? `${SECRET_LABELS[name]} saved` : `${SECRET_LABELS[name]} cleared`);
    setValues((v) => ({ ...v, [name]: '' }));
    refetch();
  };

  if (isLoading) return <Loader2 className="h-5 w-5 animate-spin text-primary" />;
  return (
    <div className="space-y-3">
      {(data?.names ?? Object.keys(SECRET_LABELS)).map((name) => {
        const isSet = data?.set.includes(name);
        return (
          <div key={name}>
            <Label htmlFor={`secret-${name}`} className="flex items-center gap-2">
              <KeyRound className="h-3.5 w-3.5" />{SECRET_LABELS[name] ?? name}
              <Badge variant="outline" className={isSet ? STATUS_COLOURS.active : ''}>{isSet ? 'Set' : 'Not set'}</Badge>
            </Label>
            <div className="mt-1.5 flex gap-2">
              <Input id={`secret-${name}`} type="password" autoComplete="off" placeholder={isSet ? 'Enter a new value to replace it' : ''}
                     value={values[name] ?? ''} onChange={(e) => setValues((v) => ({ ...v, [name]: e.target.value }))} />
              <Button variant="outline" disabled={busy !== null || !values[name]?.trim()} onClick={() => save(name, values[name])}>
                {busy === name ? <Loader2 className="h-4 w-4 animate-spin" /> : 'Save'}
              </Button>
              {isSet && <Button variant="ghost" disabled={busy !== null} onClick={() => save(name, '')}>Clear</Button>}
            </div>
          </div>
        );
      })}
    </div>
  );
}
