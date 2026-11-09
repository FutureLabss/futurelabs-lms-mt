// Shared tenancy guard for Edge Functions (plan step 7).
//
//   const ctx = await requireHub(req, { roles: ['owner', 'admin'] });
//   const { data } = await ctx.admin.from('invoices').select('*').eq('hub_id', ctx.hubId);
//
// Rules this enforces:
//  1. hub_id comes from the request (x-hub-id header or body.hub_id).
//  2. The caller's membership is checked WITH THEIR JWT before any service-role work.
//  3. The service-role client bypasses RLS, so every query must filter .eq('hub_id', ctx.hubId).
//  4. Per-hub secrets come from Vault, never from Deno.env.
import { createClient, type SupabaseClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';

const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!;
const ANON_KEY = Deno.env.get('SUPABASE_ANON_KEY')!;
const SERVICE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

export type HubRole =
  | 'owner' | 'admin' | 'manager' | 'staff' | 'marketing' | 'student' | 'sponsor';

export class HttpError extends Error {
  constructor(public status: number, message: string) { super(message); }
}

export interface HubContext {
  hubId: string;
  userId: string;
  roles: HubRole[];
  isPlatformAdmin: boolean;
  /** RLS-enforced client acting as the caller, with x-hub-id set */
  asUser: SupabaseClient;
  /** service-role client — ALWAYS filter by hubId */
  admin: SupabaseClient;
  secret: (name: string) => Promise<string | null>;
}

export const serviceClient = () =>
  createClient(SUPABASE_URL, SERVICE_KEY, { auth: { persistSession: false } });

export async function requireHub(
  req: Request,
  opts: { roles?: HubRole[]; body?: { hub_id?: string } } = {},
): Promise<HubContext> {
  const authHeader = req.headers.get('Authorization');
  if (!authHeader) throw new HttpError(401, 'Missing Authorization');

  const hubId = req.headers.get('x-hub-id') ?? opts.body?.hub_id ?? '';
  if (!UUID_RE.test(hubId)) throw new HttpError(400, 'Missing or invalid hub id');

  // Caller's own client: RLS + current_hub_id() decide what they can see.
  const asUser = createClient(SUPABASE_URL, ANON_KEY, {
    auth: { persistSession: false },
    global: { headers: { Authorization: authHeader, 'x-hub-id': hubId } },
  });

  const { data: { user }, error: uErr } = await asUser.auth.getUser();
  if (uErr || !user) throw new HttpError(401, 'Invalid session');

  // get_my_hubs runs as the caller: only hubs they belong to (or all, for platform admins).
  const { data: hubs, error: hErr } = await asUser.rpc('get_my_hubs');
  if (hErr) throw new HttpError(500, hErr.message);
  const hub = (hubs ?? []).find((h: { hub_id: string }) => h.hub_id === hubId);
  if (!hub) throw new HttpError(403, 'Not a member of this hub');

  const roles = (hub.roles ?? []) as HubRole[];
  const { data: isPlatformAdmin } = await asUser.rpc('is_platform_admin');

  if (opts.roles?.length && !isPlatformAdmin && !opts.roles.some((r) => roles.includes(r))) {
    throw new HttpError(403, 'Insufficient role in this hub');
  }

  const admin = serviceClient();
  return {
    hubId, userId: user.id, roles, isPlatformAdmin: !!isPlatformAdmin, asUser, admin,
    secret: (name) => getHubSecret(admin, hubId, name),
  };
}

export async function getHubSecret(admin: SupabaseClient, hubId: string, name: string) {
  const { data, error } = await admin.rpc('get_hub_secret', { p_hub_id: hubId, p_name: name });
  if (error) throw new HttpError(500, `Secret lookup failed: ${error.message}`);
  return (data as string | null) ?? null;
}

/**
 * Cron jobs (check-due-reminders, send-weekly-digest, refresh_student_risk_flags…):
 * loop over active hubs; pass hub_id explicitly on every write.
 * One hub failing does not stop the others.
 */
export async function forEachActiveHub(
  fn: (hub: { id: string; slug: string; time_zone: string }, admin: SupabaseClient) => Promise<void>,
) {
  const admin = serviceClient();
  const { data, error } = await admin
    .from('hubs')
    .select('id, slug, hub_settings!inner(time_zone)')
    .in('status', ['trial', 'active']);
  if (error) throw error;

  const results: Array<{ hub: string; ok: boolean; error?: string }> = [];
  for (const h of data ?? []) {
    const settings = Array.isArray(h.hub_settings) ? h.hub_settings[0] : h.hub_settings;
    try {
      await fn({ id: h.id, slug: h.slug, time_zone: settings.time_zone }, admin);
      results.push({ hub: h.slug, ok: true });
    } catch (e) {
      results.push({ hub: h.slug, ok: false, error: String(e) });
    }
  }
  return results;
}

/** Local hour in a hub's time zone — for "send at 09:00 hub time" jobs. */
export function hubLocalHour(timeZone: string, at = new Date()) {
  return Number(new Intl.DateTimeFormat('en-GB', { hour: '2-digit', hour12: false, timeZone }).format(at));
}

export function errorResponse(e: unknown, cors: Record<string, string> = {}) {
  const status = e instanceof HttpError ? e.status : 500;
  return new Response(JSON.stringify({ error: (e as Error).message }), {
    status, headers: { ...cors, 'Content-Type': 'application/json' },
  });
}
