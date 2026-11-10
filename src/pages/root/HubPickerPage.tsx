import { useEffect, useState } from 'react';
import { Link, Navigate } from 'react-router-dom';
import { supabase } from '@/lib/supabase';
import { useAuth } from '@/hooks/useAuth';
import { hubUrl } from '@/hubs/resolveHub';
import { platformName } from '@/hubs/usePublicHub';
import { Button } from '@/components/ui/button';
import { Badge } from '@/components/ui/badge';
import { ArrowRight, Building2, Loader2 } from 'lucide-react';

interface MyHub { hub_id: string; slug: string; name: string; status: string; roles: string[] | null }

// Root domain /hubs: every hub the signed-in person can open. Opening one is a
// full page load on that hub's own host (never a /:hubSlug path).
export default function HubPickerPage() {
  const { user, loading: authLoading, signOut } = useAuth();
  const [hubs, setHubs] = useState<MyHub[] | null>(null);
  const [isPlatformAdmin, setIsPlatformAdmin] = useState(false);

  useEffect(() => {
    if (!user) return;
    Promise.all([supabase.rpc('get_my_hubs'), supabase.rpc('is_platform_admin')])
      .then(([h, p]) => {
        setHubs((h.data as MyHub[] | null) ?? []);
        setIsPlatformAdmin(!!p.data);
      });
  }, [user]);

  const single = hubs?.length === 1 && !isPlatformAdmin ? hubs[0] : null;
  useEffect(() => {
    if (single) window.location.assign(hubUrl(single.slug, '/'));
  }, [single]);

  if (authLoading) return null;
  if (!user) return <Navigate to="/login?next=/hubs" replace />;

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4">
      <div className="w-full max-w-lg space-y-6">
        <div className="text-center">
          <h1 className="text-3xl font-heading font-bold">{platformName()}</h1>
          <p className="text-muted-foreground mt-2">Choose where to go</p>
        </div>

        {hubs === null || single ? (
          <div className="flex justify-center py-10"><Loader2 className="h-6 w-6 animate-spin text-muted-foreground" /></div>
        ) : hubs.length === 0 ? (
          <div className="rounded-xl border p-6 text-center text-sm text-muted-foreground">
            Your account is not part of any hub yet. If you were invited, open the link in your invitation email.
          </div>
        ) : (
          <ul className="space-y-3">
            {hubs.map((h) => (
              <li key={h.hub_id}>
                <button
                  type="button"
                  onClick={() => window.location.assign(hubUrl(h.slug, '/'))}
                  className="w-full flex items-center justify-between rounded-xl border bg-card p-4 text-left hover:border-primary transition-colors"
                >
                  <span className="flex items-center gap-3">
                    <Building2 className="h-5 w-5 text-muted-foreground" />
                    <span>
                      <span className="font-medium block">{h.name}</span>
                      <span className="text-xs text-muted-foreground">{(h.roles ?? []).join(', ') || 'platform admin'}</span>
                    </span>
                  </span>
                  <span className="flex items-center gap-2">
                    {h.status !== 'active' && <Badge variant="outline">{h.status}</Badge>}
                    <ArrowRight className="h-4 w-4" />
                  </span>
                </button>
              </li>
            ))}
          </ul>
        )}

        <div className="flex justify-between items-center">
          {isPlatformAdmin ? (
            <Button asChild variant="outline"><Link to="/platform/hubs">Manage hubs</Link></Button>
          ) : <span />}
          <Button variant="ghost" onClick={() => signOut()}>Sign out</Button>
        </div>
      </div>
    </div>
  );
}
