// Example wiring for App.tsx: every authenticated route lives under /:hubSlug.
// Public pages resolve their hub on the server (get_public_hub / tokens), not via HubProvider.
import { Navigate, Route, Routes } from 'react-router-dom';
import { HubProvider, useHub } from '@/hubs/HubProvider';
import { useEffect, useState } from 'react';
import { supabase } from '@/integrations/supabase/client';

// Old bookmarks (/finance, /students/123) -> the user's only hub, or the picker.
function LegacyRedirect() {
  const [target, setTarget] = useState<string | null>(null);
  useEffect(() => {
    supabase.rpc('get_my_hubs').then(({ data }) => {
      const path = window.location.pathname + window.location.search;
      setTarget(data?.length === 1 ? `/${data[0].slug}${path}` : '/hubs');
    });
  }, []);
  return target ? <Navigate to={target} replace /> : null;
}

// Gate a page by hub role (replaces the old global isAdmin checks)
function RequireRole({ any, children }: { any: Parameters<ReturnType<typeof useHub>['hasRole']>; children: JSX.Element }) {
  const { hasRole } = useHub();
  return hasRole(...any) ? children : <Navigate to=".." replace />;
}

export function AppRoutes() {
  return (
    <Routes>
      {/* public, hub resolved from slug or token on the server */}
      <Route path="/:hubSlug/enroll" element={<div>EnrollPage</div>} />
      <Route path="/certificate/:code" element={<div>CertificatePage</div>} />
      <Route path="/reconnect/:token" element={<div>ReconnectPage</div>} />

      {/* hub picker for people in several hubs */}
      <Route path="/hubs" element={<div>HubPickerPage</div>} />

      {/* authenticated, hub-scoped */}
      <Route path="/:hubSlug/*" element={<HubProvider><HubRoutes /></HubProvider>} />

      <Route path="*" element={<LegacyRedirect />} />
    </Routes>
  );
}

function HubRoutes() {
  return (
    <Routes>
      <Route index element={<div>Dashboard</div>} />
      <Route path="finance/*" element={
        <RequireRole any={['owner', 'admin']}><div>FinancePage</div></RequireRole>} />
      <Route path="settings/*" element={
        <RequireRole any={['owner', 'admin']}><div>HubSettingsPage</div></RequireRole>} />
    </Routes>
  );
}
