import {useQuery} from '@tanstack/react-query';
import {overrun} from '../api/overrun';
import { Navigate, NavLink, Outlet, useOutletContext } from 'react-router';
import { useAuth, useMe } from '../auth/auth';

import {staffIdentity} from '../api/staffIdentity';
import {notificationPage} from '../api/auditInbox';
import {humanize} from '../lib/format';
import '../styles/staff-identity.css';
import { visibleAdminNavigation } from '../lib/adminNavigation';
import { Loading } from './ui';

type LandingContext = { pending: boolean; firstRoute: string | undefined };
export function AdminLanding() {
  const {pending, firstRoute} = useOutletContext<LandingContext>();
  if (pending) return <Loading label="Checking available workspaces" />;
  return firstRoute ? <Navigate to={firstRoute} replace /> : <p role="status">No Admin workspace is available for this account.</p>;
}

export function Layout() {
  const { signOut } = useAuth();
  const me = useMe();
  const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
  const identity=useQuery({queryKey:['staff-identity',me.id],queryFn:()=>staffIdentity(me.id),retry:false,staleTime:0});
  // Share the first inbox page with the notifications screen; no extra polling.
  const inbox=useQuery({queryKey:['staff-notifications',me.id,false,null],queryFn:()=>notificationPage(false,null),enabled:me.accountType==='staff',retry:false});
  const unread=inbox.isSuccess&&!inbox.error?inbox.data.unreadCount:null;
  const visible = visibleAdminNavigation(me, cap.error ? undefined : cap.data);
  if(identity.isSuccess&&identity.data.roles.includes('owner')){
    visible.push({to:'/staff-directory',label:'Staff directory'},{to:'/deal-brokers',label:'Deal Brokers'},{to:'/audit-log',label:'Audit log'});
  }
  if(me.accountType==='staff')visible.push({to:'/notifications',label:'Notifications'});
  return (
    <div className="shell">
      <a className="skip-link" href="#main">
        Skip to content
      </a>
      <aside className="sidebar">
        <div className="brand">
          Shehnat <span className="brand-sub">Admin</span>
        </div>
        <nav aria-label="Main">
          <ul>
            {visible.map((n) => (
              <li key={n.to}>
                <NavLink to={n.to} className={({ isActive }) => `nav-link ${isActive ? 'is-active' : ''}`}>
                  {n.label}{n.to==='/notifications'&&unread!==null&&unread!=='0'&&<span className="staff-nav-unread"> · {unread} unread</span>}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
        <div className="sidebar-footer">
          <div className="sidebar-user staff-identity" aria-live="polite">
            {identity.isPending?'Loading staff identity…':identity.error?'Staff identity unavailable':<>
              <strong>{identity.data.displayName??identity.data.email}</strong>
              <span>{identity.data.roles.length?identity.data.roles.map(humanize).join(' · '):'No active roles'}</span>
              {identity.data.displayName===null&&<span>Display name not configured</span>}
            </>}
          </div>
          <button type="button" className="btn btn-ghost-inverse" onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </aside>
      <main id="main" className="main">
        <Outlet context={{pending: identity.isPending || cap.isPending, firstRoute: visible[0]?.to} satisfies LandingContext} />
      </main>
    </div>
  );
}
