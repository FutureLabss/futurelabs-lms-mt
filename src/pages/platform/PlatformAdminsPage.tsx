// /platform/admins: who can run the whole platform. Adding needs an existing
// sign-in; the last admin can't be removed (platform_add/remove_admin, 0019).
import { useState } from 'react';
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { untypedRpc } from '@/lib/untypedRpc';
import { useAuth } from '@/hooks/useAuth';
import { PageHeader } from '@/components/shared/PageHeader';
import { DataTable } from '@/components/shared/DataTable';
import { Button } from '@/components/ui/button';
import { Input } from '@/components/ui/input';
import { Label } from '@/components/ui/label';
import { Badge } from '@/components/ui/badge';
import { Dialog, DialogContent, DialogDescription, DialogFooter, DialogHeader, DialogTitle } from '@/components/ui/dialog';
import { toast } from 'sonner';
import { Loader2, Plus, Trash2 } from 'lucide-react';
import { formatDate } from '@/lib/hubFormat';

interface PlatformAdmin {
  user_id: string;
  email: string;
  full_name: string | null;
  granted_by_email: string | null;
  granted_at: string;
}

export default function PlatformAdminsPage() {
  const { user } = useAuth();
  const queryClient = useQueryClient();
  const [addOpen, setAddOpen] = useState(false);
  const [removing, setRemoving] = useState<PlatformAdmin | null>(null);

  const { data: admins = [], isLoading } = useQuery({
    queryKey: ['platform-admins'],
    queryFn: async () => {
      const { data, error } = await untypedRpc('platform_list_admins');
      if (error) throw error;
      return (data ?? []) as PlatformAdmin[];
    },
  });
  const refetch = () => queryClient.invalidateQueries({ queryKey: ['platform-admins'] });

  const columns = [
    { key: 'email', header: 'Admin', render: (a: PlatformAdmin) => (
      <div>
        <p className="font-medium">
          {a.full_name || a.email}
          {a.user_id === user?.id && <Badge variant="outline" className="ml-2">You</Badge>}
        </p>
        {a.full_name && <p className="text-xs text-muted-foreground">{a.email}</p>}
      </div>
    ) },
    { key: 'granted_by_email', header: 'Added by', render: (a: PlatformAdmin) => (
      <span className="text-sm text-muted-foreground">{a.granted_by_email ?? 'Set up directly'}</span>
    ) },
    { key: 'granted_at', header: 'Since', render: (a: PlatformAdmin) => formatDate(a.granted_at) },
    { key: 'actions', header: '', exportable: false, render: (a: PlatformAdmin) => (
      <div className="flex justify-end">
        <Button size="sm" variant="ghost" disabled={admins.length <= 1} onClick={() => setRemoving(a)}
                title={admins.length <= 1 ? 'The last platform admin cannot be removed' : 'Remove'}>
          <Trash2 className="h-4 w-4" />
        </Button>
      </div>
    ) },
  ];

  return (
    <div>
      <PageHeader
        title="Platform admins"
        description="Platform admins create hubs and have full admin access in every hub."
        actions={<Button onClick={() => setAddOpen(true)}><Plus className="mr-2 h-4 w-4" />Add admin</Button>}
      />
      {isLoading
        ? <div className="flex justify-center py-20"><Loader2 className="h-7 w-7 animate-spin text-primary" /></div>
        : <DataTable columns={columns} data={admins} emptyMessage="No platform admins" />}

      <AddAdminDialog open={addOpen} onClose={() => setAddOpen(false)} onAdded={refetch} />
      {removing && (
        <RemoveAdminDialog admin={removing} isSelf={removing.user_id === user?.id}
                           onClose={() => setRemoving(null)} onRemoved={refetch} />
      )}
    </div>
  );
}

function AddAdminDialog({ open, onClose, onAdded }: { open: boolean; onClose: () => void; onAdded: () => void }) {
  const [email, setEmail] = useState('');
  const [saving, setSaving] = useState(false);

  const submit = async () => {
    if (!email.trim()) return toast.error('Enter an email');
    setSaving(true);
    const { error } = await untypedRpc('platform_add_admin', { p_email: email });
    setSaving(false);
    if (error) return toast.error(error.message);
    toast.success(`${email.trim()} is now a platform admin`);
    setEmail('');
    onAdded(); onClose();
  };

  return (
    <Dialog open={open} onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>Add platform admin</DialogTitle>
          <DialogDescription>
            They need a sign-in already (any hub membership, or a user created in Supabase Auth).
            They get full admin access in every hub.
          </DialogDescription>
        </DialogHeader>
        <div>
          <Label htmlFor="admin-email">Email</Label>
          <Input id="admin-email" type="email" className="mt-1.5" value={email}
                 onChange={(e) => setEmail(e.target.value)} onKeyDown={(e) => e.key === 'Enter' && submit()} />
        </div>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button onClick={submit} disabled={saving}>{saving && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Add</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}

function RemoveAdminDialog({ admin, isSelf, onClose, onRemoved }:
  { admin: PlatformAdmin; isSelf: boolean; onClose: () => void; onRemoved: () => void }) {
  const [saving, setSaving] = useState(false);

  const submit = async () => {
    setSaving(true);
    const { error } = await untypedRpc('platform_remove_admin', { p_user_id: admin.user_id });
    setSaving(false);
    if (error) return toast.error(error.message);
    toast.success(`${admin.email} is no longer a platform admin`);
    onClose();
    if (isSelf) window.location.assign('/hubs');
    else onRemoved();
  };

  return (
    <Dialog open onOpenChange={(o) => !o && onClose()}>
      <DialogContent className="max-w-md">
        <DialogHeader>
          <DialogTitle>Remove {admin.full_name || admin.email}?</DialogTitle>
          <DialogDescription>
            {isSelf
              ? 'You will lose access to these platform pages straight away. Your hub memberships stay.'
              : 'They keep any hub memberships they have, but lose platform access and admin rights in other hubs.'}
          </DialogDescription>
        </DialogHeader>
        <DialogFooter>
          <Button variant="outline" onClick={onClose}>Cancel</Button>
          <Button variant="destructive" onClick={submit} disabled={saving}>
            {saving && <Loader2 className="mr-2 h-4 w-4 animate-spin" />}Remove
          </Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  );
}
