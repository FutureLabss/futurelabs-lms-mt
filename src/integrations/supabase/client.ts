// Supabase client that sends the active hub on every call (plan step 6).
// The hub comes from the URL (/:hubSlug/...) via HubProvider, never from storage,
// so two tabs can show two hubs. RLS reads it through current_hub_id().
import { createClient } from '@supabase/supabase-js';
import type { Database } from './types';

const url = import.meta.env.VITE_SUPABASE_URL as string;
const anonKey = import.meta.env.VITE_SUPABASE_ANON_KEY as string;

let activeHubId: string | null = null;

/** Called by HubProvider whenever the URL's hub changes. null = no hub (public pages). */
export const setActiveHub = (id: string | null) => {
  activeHubId = id;
};
export const getActiveHub = () => activeHubId;

export const supabase = createClient<Database>(url, anonKey, {
  global: {
    fetch: (input, init = {}) => {
      const headers = new Headers(init.headers);
      if (activeHubId) headers.set('x-hub-id', activeHubId);
      else headers.delete('x-hub-id');
      return fetch(input, { ...init, headers });
    },
  },
});
