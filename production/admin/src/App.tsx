import { BrowserRouter, Link, Navigate, Route, Routes } from 'react-router';
import { useAuth } from './auth/auth';
import { Layout } from './components/Layout';
import { Loading, Page } from './components/ui';
import { ApprovalsPage } from './pages/ApprovalsPage';
import { CallbackPage } from './pages/CallbackPage';
import { KycReviewPage } from './pages/KycReviewPage';
import { ListingDetailPage } from './pages/ListingDetailPage';
import { ListingReviewPage } from './pages/ListingReviewPage';
import { ListingsPage } from './pages/ListingsPage';
import { LoginPage } from './pages/LoginPage';
import { ManagerReviewPage } from './pages/ManagerReviewPage';
import { SettingsPage } from './pages/SettingsPage';

function Protected() {
  const { state } = useAuth();
  if (state.status === 'loading') {
    return (
      <main className="login">
        <Loading label="Checking your session" />
      </main>
    );
  }
  if (state.status === 'signedOut') return <LoginPage />;
  return <Layout />;
}

function NotFound() {
  return (
    <Page title="Page not found">
      <p>
        <Link to="/approvals">Go to the review queue</Link>
      </p>
    </Page>
  );
}

export function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route path="/callback" element={<CallbackPage />} />
        <Route element={<Protected />}>
          <Route index element={<Navigate to="/approvals" replace />} />
          <Route path="approvals" element={<ApprovalsPage />} />
          <Route path="kyc/:id" element={<KycReviewPage />} />
          <Route path="deal-broker-registrations/:id" element={<ManagerReviewPage />} />
          <Route path="listing-reviews/:id" element={<ListingReviewPage />} />
          <Route path="listings" element={<ListingsPage />} />
          <Route path="listings/:id" element={<ListingDetailPage />} />
          <Route path="settings" element={<SettingsPage />} />
          <Route path="*" element={<NotFound />} />
        </Route>
      </Routes>
    </BrowserRouter>
  );
}
