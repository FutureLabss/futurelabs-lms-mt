// Self-serve demo access is switched off. It used to email anyone who asked an
// admin invitation into a shared demo hub, relying on demo expiry to take the
// access away again; demo expiry was dropped in the multi-tenant port (and
// hub_invitations.is_demo with it), so the same flow would now hand out permanent
// admin rights to a real hub. Prospects use send-demo-inquiry instead; a platform
// admin can create a sandbox hub for them from /platform/hubs.
import { corsHeaders, preflight } from '../_shared/cors.ts';

Deno.serve((req) => {
  if (req.method === 'OPTIONS') return preflight(req);
  return new Response(
    JSON.stringify({ error: 'Self-serve demo access is no longer available. Please request a demo instead.' }),
    { status: 410, headers: { ...corsHeaders(req), 'Content-Type': 'application/json' } },
  );
});
