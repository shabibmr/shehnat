import { useEffect, useState } from 'react';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { ApiError } from './api/client';
import { DraftOwnerContext } from './lib/draft';
import { BrowserRouter, Link, Route, Routes } from 'react-router';
import { useAuth } from './auth/auth';
import { AdminLanding, Layout } from './components/Layout';
import { Loading, Page } from './components/ui';
import { ApprovalsPage } from './pages/ApprovalsPage';
import { KycReviewPage } from './pages/KycReviewPage';
import { ListingDetailPage } from './pages/ListingDetailPage';
import { ListingReviewPage } from './pages/ListingReviewPage';
import { ListingsPage } from './pages/ListingsPage';
import { ActiveDealsPage, OpportunitiesPage, ShipmentsPage } from './pages/DealListPages';
import { ShipmentPage } from './pages/ShipmentPage';
import { LoginPage } from './pages/LoginPage';
import { ManagerReviewPage } from './pages/ManagerReviewPage';
import { RejectedRegistrationsPage } from './pages/RejectedRegistrationsPage';
import { ShareholdersPage } from './pages/ShareholdersPage';
import { SalesProceedsPage } from './pages/SalesProceedsPage';
import { OverrunPage } from './pages/OverrunPage';
import { TreasuryPage } from './pages/TreasuryPage';
import { SettingsPage } from './pages/SettingsPage';
import {ManualTopupsPage} from './pages/ManualTopupsPage';
import {BankAccountsPage} from './pages/BankAccountsPage';
import {StaffDirectoryPage} from './pages/StaffDirectoryPage';
import { StaffCreatePage } from './pages/StaffCreatePage';
import { RolesPage } from './pages/RolesPage';
import { ChangePasswordPage } from './pages/ChangePasswordPage';
import {BrokersPage} from './pages/BrokersPage';
import {BrokerProfilePage} from './pages/BrokerProfilePage';
import {BrokerRegistrationPage,BrokerRegistrationsPage} from './pages/BrokerRegistrationPages';
import {AuditLogPage} from './pages/AuditLogPage';
import {StaffNotificationsPage} from './pages/StaffNotificationsPage';
import { SectionPage } from './pages/SectionPage';
import { DashboardPage } from './pages/DashboardPage';
import { MastersPage } from './pages/MastersPage';
import { ProductsPage } from './pages/ProductsPage';
import { UnitsPage } from './pages/UnitsPage';
import { PortsPage } from './pages/PortsPage';
import { CountriesPage } from './pages/CountriesPage';
import { CurrenciesPage } from './pages/CurrenciesPage';
import { AccountingPage } from './pages/AccountingPage';
import { InvestorCreatePage } from './pages/InvestorCreatePage';
import { AddInvestmentPage } from './pages/AddInvestmentPage';
import { InvestorInvestmentsPage } from './pages/InvestorInvestmentsPage';
import { InvestorKycPage } from './pages/InvestorKycPage';
import { InvestorReportsPage } from './pages/InvestorReportsPage';
import { InvestorTransactionsPage } from './pages/InvestorTransactionsPage';
import { InvestorPage } from './pages/InvestorPage';
import { InvestorRenewalsPage } from './pages/InvestorRenewalsPage';
import { InvestorsPage } from './pages/InvestorsPage';
import { InvestorsDashboardPage } from './pages/InvestorsDashboardPage';
import { ReportsPage } from './pages/ReportsPage';

// A fresh cache for each mounted authorized session; never share prior staff data.
function StaffSession({owner}:{owner:string}){
 const {refresh}=useAuth();
 // Re-read server permissions when returning to the workspace; never infer them from the UI.
 useEffect(()=>{
  const onFocus=()=>{if(document.visibilityState==='visible')void refresh();};
  window.addEventListener('focus',onFocus);
  return ()=>window.removeEventListener('focus',onFocus);
 },[refresh]);
 const [client]=useState(()=>new QueryClient({defaultOptions:{queries:{staleTime:15000,refetchOnWindowFocus:true,retry:(count,e)=>!(e instanceof ApiError&&e.status<500)&&count<2},mutations:{retry:false}}}));
 return <DraftOwnerContext.Provider value={owner}><QueryClientProvider client={client}><Layout /></QueryClientProvider></DraftOwnerContext.Provider>;
}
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
  // Discard cached protected data when the server reports a changed access scope.
  const accessScope=JSON.stringify([state.me.id,[...state.me.permissions].sort(),state.me.canReopenRegistrations===true]);
  return <StaffSession key={accessScope} owner={state.me.id} />;
}

function NotFound() {
  return (
    <Page title="Page not found">
      <p>
        <Link to="/">Go to your Admin workspace</Link>
      </p>
    </Page>
  );
}

export function App() {
  return (
    <BrowserRouter>
      <Routes>
        <Route element={<Protected />}>
          <Route index element={<AdminLanding />} />
          <Route path="dashboard" element={<DashboardPage />} />
          <Route path="masters" element={<MastersPage />} />
          <Route path="masters/products" element={<ProductsPage />} />
          <Route path="masters/units" element={<UnitsPage />} />
          <Route path="masters/ports" element={<PortsPage />} />
          <Route path="masters/countries" element={<CountriesPage />} />
          <Route path="masters/currencies" element={<CurrenciesPage />} />
          {['/brokers','/opportunities','/shipments-payouts','/treasury-desk','/users-access','/documents'].map(
            (to) => <Route key={to} path={to} element={<SectionPage to={to} />} />,
          )}
          <Route path="investors" element={<InvestorsDashboardPage />} />
          <Route path="investors/directory" element={<InvestorsPage />} />
          <Route path="investors/renewals" element={<InvestorRenewalsPage />} />
          <Route path="investors/new" element={<InvestorCreatePage />} />
          <Route path="investors/:id" element={<InvestorPage />} />
          <Route path="investors/:id/kyc" element={<InvestorKycPage />} />
          <Route path="investors/:id/investments" element={<InvestorInvestmentsPage />} />
          <Route path="investors/:id/transactions" element={<InvestorTransactionsPage />} />
          <Route path="investors/:id/reports" element={<InvestorReportsPage />} />
          <Route path="investments" element={<AddInvestmentPage />} />
          <Route path="accounting" element={<AccountingPage />} />
          <Route path="reports" element={<ReportsPage />} />
          <Route path="approvals" element={<ApprovalsPage />} />
          <Route path="kyc/:id" element={<KycReviewPage />} />
          {/* The key keeps filters and pages apart from the general review queue. */}
          <Route path="brokers/new" element={<InvestorCreatePage key="broker" broker />} />
          <Route path="brokers/registrations" element={<BrokerRegistrationsPage />} />
          <Route path="brokers/registrations/:id" element={<BrokerRegistrationPage />} />
          <Route path="brokers/registrations/:id/kyc" element={<InvestorKycPage broker />} />
          <Route path="brokers/approvals" element={<ApprovalsPage key="broker" scope="broker" />} />
          <Route path="deal-broker-registrations/:id" element={<ManagerReviewPage />} />
          <Route path="listing-reviews/:id" element={<ListingReviewPage />} />
          <Route path="listings" element={<ListingsPage />} />
          <Route path="listings/:id" element={<ListingDetailPage />} />
          <Route path="opportunities/all" element={<OpportunitiesPage />} />
          <Route path="opportunities/funding" element={<ActiveDealsPage />} />
          <Route path="shipments" element={<ShipmentsPage />} />
          <Route path="shipments/:id" element={<ShipmentPage />} />
          <Route path="rejected-registrations" element={<RejectedRegistrationsPage />} />
          <Route path="shareholders" element={<ShareholdersPage />} />
          <Route path="sales-proceeds" element={<SalesProceedsPage />} />
          <Route path="overrun" element={<OverrunPage />} />
          <Route path="treasury" element={<TreasuryPage />} />
          <Route path="manual-topups" element={<ManualTopupsPage />} />
          <Route path="bank-accounts" element={<BankAccountsPage />} />
          <Route path="settings" element={<SettingsPage />} />
          <Route path="staff-directory" element={<StaffDirectoryPage />} />
          <Route path="create-staff" element={<StaffCreatePage />} />
          <Route path="roles" element={<RolesPage />} />
          <Route path="change-password" element={<ChangePasswordPage />} />
          <Route path="deal-brokers" element={<BrokersPage />} />
          <Route path="deal-brokers/:partyId/:tab?" element={<BrokerProfilePage />} />
          <Route path="audit-log" element={<AuditLogPage />} />
          <Route path="notifications" element={<StaffNotificationsPage />} />
          <Route path="*" element={<NotFound />} />
        </Route>
      </Routes>
    </BrowserRouter>
  );
}
