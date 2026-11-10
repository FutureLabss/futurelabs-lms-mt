// Transactional and marketing email through Resend, sent as the hub.
// RESEND_API_KEY is the platform's sending account (env). The sender is
// hub_settings.email_from, else "<hub name> <EMAIL_FROM_ADDRESS>" (platform env),
// so every hub's mail carries its own name. Returns Resend's message id.
import type { HubInfo } from './hubInfo.ts';

export interface OutgoingEmail {
  to: string | string[];
  subject: string;
  html: string;
  text?: string;
  reply_to?: string | null;
  /** overrides the sender's display name (e.g. an onboarding step's from_name) */
  from_name?: string | null;
  headers?: Record<string, string>;
}

export function senderFor(hub: Pick<HubInfo, 'name' | 'email_from'>, fromName?: string | null): string {
  const fallback = Deno.env.get('EMAIL_FROM_ADDRESS');
  const configured = hub.email_from?.trim() || null;
  const address = configured?.match(/<([^>]+)>/)?.[1] ?? configured ?? fallback;
  if (!address) throw new Error('No sender: set hub_settings.email_from or EMAIL_FROM_ADDRESS');
  const name = fromName?.trim() || (configured?.includes('<') ? configured.split('<')[0].trim() : hub.name);
  return `${name.replace(/[<>"]/g, '')} <${address}>`;
}

export async function sendEmail(hub: Pick<HubInfo, 'name' | 'email_from' | 'contact_email'>, e: OutgoingEmail): Promise<string | null> {
  const key = Deno.env.get('RESEND_API_KEY');
  if (!key) throw new Error('RESEND_API_KEY not configured');
  const res = await fetch('https://api.resend.com/emails', {
    method: 'POST',
    headers: { Authorization: `Bearer ${key}`, 'Content-Type': 'application/json' },
    body: JSON.stringify({
      from: senderFor(hub, e.from_name),
      to: Array.isArray(e.to) ? e.to : [e.to],
      subject: e.subject,
      html: e.html,
      ...(e.text ? { text: e.text } : {}),
      ...((e.reply_to ?? hub.contact_email) ? { reply_to: e.reply_to ?? hub.contact_email } : {}),
      ...(e.headers ? { headers: e.headers } : {}),
    }),
  });
  const body = await res.json().catch(() => ({}));
  if (!res.ok) throw new Error(`Resend ${res.status}: ${body?.message ?? JSON.stringify(body)}`);
  return body?.id ?? null;
}
