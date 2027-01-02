import {useQuery} from '@tanstack/react-query';
import {overrun} from '../api/overrun';
import { Link, Navigate, NavLink, Outlet } from 'react-router';
import { useAuth, useMe } from '../auth/auth';

import {staffIdentity} from '../api/staffIdentity';
import {notificationPage} from '../api/auditInbox';
import {roleLabel} from '../lib/roles';
import '../styles/staff-identity.css';
import { visibleAdminNavigation } from '../lib/adminNavigation';
import { Loading } from './ui';
import { useAdmin, type AdminContext } from '../pages/SectionPage';

export function AdminLanding() {
  const {pending, sections} = useAdmin();
  if (pending) return <Loading label="Checking available workspaces" />;
  return sections.length ? <Navigate to="/dashboard" replace /> : <p role="status">No Admin workspace is available for this account.</p>;
}

export function Layout() {
  const { signOut } = useAuth();
  const me = useMe();
  const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
  const identity=useQuery({queryKey:['staff-identity',me.id],queryFn:()=>staffIdentity(me.id),retry:false,staleTime:0});
  // Share the first inbox page with the notifications screen; no extra polling.
  const inbox=useQuery({queryKey:['staff-notifications',me.id,false,null],queryFn:()=>notificationPage(false,null),enabled:me.accountType==='staff',retry:false});
  const unread=inbox.isSuccess&&!inbox.error?inbox.data.unreadCount:null;
  const ownerRole = identity.isSuccess && identity.data.roles.includes('owner');
  const sections = visibleAdminNavigation(me, cap.error ? undefined : cap.data, ownerRole);
  if(me.accountType==='staff')sections.push({to:'/notifications',label:'Notifications',items:[]});
  const linkClass=({ isActive }: {isActive: boolean}) => `nav-link ${isActive ? 'is-active' : ''}`;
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
            {sections.map((section) => (
              <li key={section.to}>
                <NavLink to={section.to} end className={linkClass}>
                  {section.label}{section.to==='/notifications'&&unread!==null&&unread!=='0'&&<span className="staff-nav-unread"> · {unread} unread</span>}
                </NavLink>
                {section.items.length > 0 && (
                  <ul className="nav-sub">
                    {section.items.map((item) => (
                      <li key={item.to}>
                        <NavLink to={item.to} className={linkClass}>{item.label}</NavLink>
                      </li>
                    ))}
                  </ul>
                )}
              </li>
            ))}
          </ul>
        </nav>
        <div className="sidebar-footer">
          <div className="sidebar-user staff-identity" aria-live="polite">
            {identity.isPending?'Loading staff identity…':identity.error?'Staff identity unavailable':<>
              <strong>{identity.data.displayName??identity.data.username??identity.data.email}</strong>
              <span>{identity.data.roles.length?identity.data.roles.map((code,i)=>roleLabel({code,name:identity.data.roleNames[i]??code})).join(' · '):'No active roles'}</span>
              {identity.data.displayName===null&&<span>Display name not configured</span>}
            </>}
          </div>
          {identity.data?.username && <Link to="/change-password" className="btn btn-ghost-inverse">Change my password</Link>}
          <button type="button" className="btn btn-ghost-inverse" onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </aside>
      <main id="main" className="main">
        <Outlet context={{pending: identity.isPending || cap.isPending, sections, ownerRole} satisfies AdminContext} />
      </main>
    </div>
  );
}
