// /platform/* on the root domain: the platform admin's own sidebar. Hub work
// (enrolments, finance, classrooms) stays on each hub's host, reached from /hubs.
import { NavLink, Outlet } from 'react-router-dom';
import { useState } from 'react';
import { Building2, CalendarClock, ClipboardList, LayoutGrid, LogOut, Menu, ShieldCheck } from 'lucide-react';
import { useAuth } from '@/hooks/useAuth';
import { platformName } from '@/hubs/usePublicHub';
import { cn } from '@/lib/utils';
import { Button } from '@/components/ui/button';
import { Sheet, SheetContent, SheetTitle } from '@/components/ui/sheet';
import { ThemeToggle } from '@/components/shared/ThemeToggle';

const NAV = [
  { to: '/platform/hubs', icon: Building2, label: 'Hubs' },
  { to: '/platform/jobs', icon: CalendarClock, label: 'Scheduled jobs' },
  { to: '/platform/admins', icon: ShieldCheck, label: 'Platform admins' },
  { to: '/platform/audit', icon: ClipboardList, label: 'Audit log' },
];

function PlatformSidebar({ mobile, onNavigate }: { mobile?: boolean; onNavigate?: () => void }) {
  const { user, signOut } = useAuth();
  const linkClass = ({ isActive }: { isActive: boolean }) => cn(
    'flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-all duration-200',
    isActive
      ? 'bg-sidebar-primary text-sidebar-primary-foreground shadow-md'
      : 'text-sidebar-foreground/70 hover:bg-sidebar-accent hover:text-sidebar-accent-foreground',
  );

  return (
    <aside className={mobile
      ? 'h-full w-full bg-sidebar text-sidebar-foreground flex flex-col'
      : 'fixed left-0 top-0 z-40 h-screen w-64 bg-sidebar text-sidebar-foreground flex flex-col border-r border-sidebar-border'}>
      <div className="px-6 py-6 border-b border-sidebar-border">
        <h1 className="font-heading text-xl font-bold tracking-tight truncate">{platformName()}</h1>
        <p className="text-xs text-sidebar-foreground/60 mt-1">Platform Admin</p>
      </div>

      <nav className="flex-1 px-3 py-4 space-y-1 overflow-y-auto">
        {NAV.map((item) => (
          <NavLink key={item.to} to={item.to} onClick={() => onNavigate?.()} className={linkClass}>
            <item.icon className="h-4 w-4" />
            {item.label}
          </NavLink>
        ))}
      </nav>

      <div className="border-t border-sidebar-border px-3 pt-2">
        <NavLink to="/hubs" onClick={() => onNavigate?.()} className={linkClass}>
          <LayoutGrid className="h-4 w-4" /> Open a hub
        </NavLink>
      </div>

      <div className="px-3 py-4">
        <div className="flex items-center gap-1 px-3 py-2 mb-1">
          <p className="flex-1 text-xs text-sidebar-foreground/60 truncate">{user?.email}</p>
          <ThemeToggle />
        </div>
        <Button
          variant="ghost"
          className="w-full justify-start gap-3 text-sidebar-foreground/70 hover:text-sidebar-foreground hover:bg-sidebar-accent"
          onClick={() => { onNavigate?.(); signOut(); }}
        >
          <LogOut className="h-4 w-4" /> Sign Out
        </Button>
      </div>
    </aside>
  );
}

export function PlatformLayout() {
  const [mobileOpen, setMobileOpen] = useState(false);

  return (
    <div className="min-h-screen bg-background">
      <div className="hidden lg:block"><PlatformSidebar /></div>

      <Sheet open={mobileOpen} onOpenChange={setMobileOpen}>
        <SheetContent side="left" className="p-0 w-72 bg-sidebar border-sidebar-border">
          <SheetTitle className="sr-only">Navigation</SheetTitle>
          <PlatformSidebar mobile onNavigate={() => setMobileOpen(false)} />
        </SheetContent>
      </Sheet>

      <main className="lg:ml-64 min-h-screen">
        <header className="lg:hidden sticky top-0 z-30 flex items-center gap-3 px-4 h-14 border-b border-border bg-background/95 backdrop-blur supports-[backdrop-filter]:bg-background/80">
          <Button variant="ghost" size="icon" className="h-9 w-9 -ml-2" onClick={() => setMobileOpen(true)} aria-label="Open menu">
            <Menu className="h-5 w-5" />
          </Button>
          <h1 className="font-heading text-lg font-bold tracking-tight">{platformName()}</h1>
        </header>
        <div className="p-4 sm:p-6 lg:p-8 max-w-7xl">
          <Outlet />
        </div>
      </main>
    </div>
  );
}
