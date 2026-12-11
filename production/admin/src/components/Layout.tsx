import {useQuery} from '@tanstack/react-query';
import {overrun} from '../api/overrun';
import { NavLink, Outlet } from 'react-router';
import { useAuth, useMe } from '../auth/auth';

import { visibleAdminNavigation } from '../lib/adminNavigation';

export function Layout() {
  const { signOut } = useAuth();
  const me = useMe();
  const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
  const visible = visibleAdminNavigation(me, cap.error ? undefined : cap.data);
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
