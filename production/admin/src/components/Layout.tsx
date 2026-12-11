import {useQuery} from '@tanstack/react-query';
import {overrun} from '../api/overrun';
import { NavLink, Outlet } from 'react-router';
import { useAuth, useMe } from '../auth/auth';

// `permission` only hides links; the server still enforces every request.
const nav: { to: string; label: string; permission?: string }[] = [
  { to: '/approvals', label: 'Review queue' },
  { to: '/listings', label: 'Listings in review' },
  { to: '/rejected-registrations', label: 'Rejected registrations' },
  { to: '/shareholders', label: 'Shareholders' },
  { to: '/overrun', label: 'Overrun funding' },
  { to: '/sales-proceeds', label: 'Sales and proceeds' },
  { to: '/settings', label: 'Settings', permission: 'settings.manage' },
];

export function Layout() {
  const { signOut } = useAuth();
  const me = useMe();
  const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
  const visible = nav.filter((n) => (n.to==='/overrun'||n.to==='/sales-proceeds')?(!cap.error&&(cap.data?.operations===true||cap.data?.finance===true)): (n.to === '/rejected-registrations' || n.to === '/shareholders') ? me.canReopenRegistrations === true : !n.permission || me.permissions.includes(n.permission));
  visible.push({to:'/notifications',label:'Notifications'});
  if(me.canReopenRegistrations===true)visible.push({to:'/audit-log',label:'Audit log'});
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
                  {n.label}
                </NavLink>
              </li>
            ))}
          </ul>
        </nav>
        <div className="sidebar-footer">
          <p className="sidebar-user" title={me.id}>
            Staff · {me.permissions.length} permissions
          </p>
          <button type="button" className="btn btn-ghost-inverse" onClick={() => void signOut()}>
            Sign out
          </button>
        </div>
      </aside>
      <main id="main" className="main">
        <Outlet />
      </main>
    </div>
  );
}
