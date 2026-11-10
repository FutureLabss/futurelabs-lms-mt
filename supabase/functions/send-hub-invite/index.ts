// Emails a hub owner/admin invitation created on /platform/hubs (root domain).
// Platform admins only. Hub, email and role come from the hub_invitations row for
// the token, not from the request body; the link opens on that hub's own host.
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.4';
import { serviceClient, errorResponse, HttpError } from '../_shared/hub.ts';
import { corsHeaders, preflight } from '../_shared/cors.ts';
import { escapeHtml } from '../_shared/digestEmail.ts';
import { loadHub } from '../_shared/hubInfo.ts';
import { sendEmail } from '../_shared/email.ts';
import { hubUrl } from '../_shared/urls.ts';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return preflight(req);
  const cors = corsHeaders(req);
  const json = (body: unknown, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, 'Content-Type': 'application/json' } });

  try {
    const auth = req.headers.get('Authorization');
    if (!auth) throw new HttpError(401, 'Not authenticated');
    const userClient = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, {
      auth: { persistSession: false },
      global: { headers: { Authorization: auth } },
    });
    const { data: userRes } = await userClient.auth.getUser();
    if (!userRes?.user) throw new HttpError(401, 'Not authenticated');
    const { data: isPlatformAdmin } = await userClient.rpc('is_platform_admin');
    if (!isPlatformAdmin) throw new HttpError(403, 'Platform admins only');

    const { token } = await req.json() as { token?: string };
    if (!token) throw new HttpError(400, 'token required');

    const admin = serviceClient();
    const { data: inv } = await admin
      .from('hub_invitations')
      .select('hub_id, email, hub_role, accepted_at')
      .eq('token', token)
      .maybeSingle();
    if (!inv) throw new HttpError(404, 'Invitation not found');
    if (inv.accepted_at) throw new HttpError(400, 'Invitation already accepted');

    const hub = await loadHub(admin, inv.hub_id);
    const email = inv.email as string;
    const inviteUrl = hubUrl(hub.slug, `/accept-hub-invitation?token=${encodeURIComponent(token)}`);

    // Try Supabase invite first (creates account if new)
    const { error: invErr } = await admin.auth.admin.inviteUserByEmail(email, { redirectTo: inviteUrl });
    if (!invErr) return json({ ok: true, method: 'supabase-invite' });

    // Existing user — send via Resend
    const hubName = escapeHtml(hub.name);
    const html = `
<!DOCTYPE html>
<html>
<head><meta charset="UTF-8"></head>
<body style="font-family:system-ui,sans-serif;background:#f4f4f5;margin:0;padding:40px 20px">
  <div style="max-width:520px;margin:0 auto;background:#fff;border-radius:16px;padding:40px;box-shadow:0 1px 3px rgba(0,0,0,.08)">
    <h1 style="font-size:22px;font-weight:700;margin:0 0 8px">You're invited to join ${hubName}</h1>
    <p style="color:#6b7280;margin:0 0 28px;font-size:15px">
      You have been invited as an administrator for <strong>${hubName}</strong>.
      Click the button below to accept and set up your hub.
    </p>
    <a href="${escapeHtml(inviteUrl)}"
       style="display:inline-block;background:#7c3aed;color:#fff;padding:14px 28px;border-radius:10px;text-decoration:none;font-weight:600;font-size:15px">
      Accept Hub Invitation
    </a>
    <p style="margin-top:28px;font-size:13px;color:#9ca3af">This link expires in 7 days. If you didn't expect this email, you can safely ignore it.</p>
  </div>
</body>
</html>`;

    await sendEmail(hub, { to: email, subject: `You're invited to manage ${hub.name}`, html });
    return json({ ok: true, method: 'resend' });
  } catch (e) {
    return errorResponse(e, cors);
  }
});
