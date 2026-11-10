import { Link, Navigate } from 'react-router-dom';
import { useAuth } from '@/hooks/useAuth';
import { platformName } from '@/hubs/usePublicHub';
import { Button } from '@/components/ui/button';

// Root domain "/": signed-in people go to their hubs; everyone else gets a way in.
export default function RootLandingPage() {
  const { user, loading } = useAuth();
  if (loading) return null;
  if (user) return <Navigate to="/hubs" replace />;

  return (
    <div className="min-h-screen bg-background flex items-center justify-center p-4">
      <div className="max-w-md text-center space-y-6">
        <h1 className="text-4xl font-heading font-bold">{platformName()}</h1>
        <p className="text-muted-foreground">
          Enrollment, invoicing and classrooms for training hubs. Each hub has its own address;
          sign in here to see the hubs you belong to.
        </p>
        <Button asChild size="lg"><Link to="/login">Sign in</Link></Button>
      </div>
    </div>
  );
}
