// HubProvider: resolves /:hubSlug to a hub the caller belongs to, loads their roles in
// that hub and its hub_settings, and points the Supabase client at it.
// useAuth() keeps the user; useHub() returns { hub, roles, settings }.
import { createContext, useContext, useEffect, useMemo, useState, type ReactNode } from 'react';
import { Navigate, useParams } from 'react-router-dom';
import { supabase, setActiveHub } from '@/integrations/supabase/client';
import { useAuth } from '@/hooks/useAuth';

export type HubRole =
  | 'owner' | 'admin' | 'manager' | 'staff' | 'marketing' | 'student' | 'sponsor';

export interface Hub {
  id: string;
  slug: string;
  name: string;
  status: 'trial' | 'active' | 'suspended';
}

export interface HubSettings {
  hub_id: string;
  branding: { name?: string; logo_path?: string; primary_color?: string };
  currency: string;
  locale: string;
  time_zone: string;
  payment_bank: { bank: string; account_name: string; account_number: string } | null;
  paystack_public_key: string | null;
  email_from: string | null;
  certificate_template: {
    logo_path?: string; signatory_name?: string; signatory_title?: string; signature_path?: string;
  };
  invoice_prefix: string;
  escalation_steps: number[];
  dropout_days: number;
}

interface HubContextValue {
  hub: Hub;
  roles: HubRole[];
  settings: HubSettings;
  /** true if the caller holds any of the given roles in this hub */
  hasRole: (...r: HubRole[]) => boolean;
  /** every hub the caller can open, for the hub picker */
  myHubs: Array<Hub & { roles: HubRole[] }>;
}

const HubContext = createContext<HubContextValue | null>(null);

type State =
  | { kind: 'loading' }
  | { kind: 'not-found' }
  | { kind: 'ready'; value: HubContextValue };

export function HubProvider({ children }: { children: ReactNode }) {
  const { hubSlug } = useParams<{ hubSlug: string }>();
  const { user } = useAuth();
  const [state, setState] = useState<State>({ kind: 'loading' });

  useEffect(() => {
    let cancelled = false;
    setState({ kind: 'loading' });
    setActiveHub(null);

    (async () => {
      const { data: hubs, error } = await supabase.rpc('get_my_hubs');
      if (cancelled) return;
      if (error || !hubs) return setState({ kind: 'not-found' });

      const myHubs = hubs.map((h) => ({
        id: h.hub_id, slug: h.slug, name: h.name,
        status: h.status as Hub['status'],
        roles: (h.roles ?? []) as HubRole[],
      }));
      const match = myHubs.find((h) => h.slug === hubSlug?.toLowerCase());
      if (!match) return setState({ kind: 'not-found' });

      setActiveHub(match.id);   // every call from here on carries x-hub-id
      const { data: settings, error: sErr } = await supabase.rpc('get_hub_settings');
      if (cancelled) return;
      if (sErr || !settings) return setState({ kind: 'not-found' });

      const { roles, ...hub } = match;
      setState({
        kind: 'ready',
        value: {
          hub, roles, myHubs,
          settings: settings as unknown as HubSettings,
          hasRole: (...r) => r.some((x) => roles.includes(x)),
        },
      });
    })();

    return () => { cancelled = true; };
  }, [hubSlug, user?.id]);

  if (state.kind === 'loading') return null; // swap for the app's skeleton
  if (state.kind === 'not-found') return <Navigate to="/hubs" replace />;
  return <HubContext.Provider value={state.value}>{children}</HubContext.Provider>;
}

export function useHub(): HubContextValue {
  const ctx = useContext(HubContext);
  if (!ctx) throw new Error('useHub() must be used inside <HubProvider> (a /:hubSlug route)');
  return ctx;
}

export function useHubSettings(): HubSettings {
  return useHub().settings;
}

/** Builds hub-relative links: hubPath('/finance') -> '/<hub-slug>/finance' */
export function useHubPath() {
  const { hub } = useHub();
  return useMemo(() => (p: string) => `/${hub.slug}${p.startsWith('/') ? p : `/${p}`}`, [hub.slug]);
}
