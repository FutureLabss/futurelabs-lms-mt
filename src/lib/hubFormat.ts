// One place for money, dates and times, driven by hub_settings.
// Replaces the hard-coded currency symbol + locale pattern (44 files) and the
// time-zone literals (17 places). scripts/check-tenant-literals.mjs blocks new ones.
import { useMemo } from 'react';
import { useHubSettings, type HubSettings } from '@/hubs/HubProvider';

type Fmt = Pick<HubSettings, 'currency' | 'locale' | 'time_zone'>;

export function formatMoney(amount: number | string | null | undefined, s: Fmt, opts?: { decimals?: boolean }) {
  const n = Number(amount ?? 0);
  return new Intl.NumberFormat(s.locale, {
    style: 'currency',
    currency: s.currency,
    minimumFractionDigits: opts?.decimals ? 2 : 0,
    maximumFractionDigits: opts?.decimals ? 2 : 0,
  }).format(n);
}

export function formatDate(d: Date | string, s: Fmt, opts: Intl.DateTimeFormatOptions = { dateStyle: 'medium' }) {
  return new Intl.DateTimeFormat(s.locale, { ...opts, timeZone: s.time_zone }).format(new Date(d));
}

/** Today's date (YYYY-MM-DD) in the hub's time zone — use for "due today", reports, etc. */
export function hubToday(s: Fmt): string {
  return new Intl.DateTimeFormat('en-CA', { timeZone: s.time_zone }).format(new Date());
}

/** Hook form: const { money, date, today } = useHubFormat(); money(1500) */
export function useHubFormat() {
  const s = useHubSettings();
  return useMemo(() => ({
    money: (a: number | string | null | undefined, o?: { decimals?: boolean }) => formatMoney(a, s, o),
    date: (d: Date | string, o?: Intl.DateTimeFormatOptions) => formatDate(d, s, o),
    today: () => hubToday(s),
    currency: s.currency,
    timeZone: s.time_zone,
  }), [s]);
}
