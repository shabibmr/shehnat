import { NavLink, Outlet } from 'react-router';
import { useAuth, useMe } from '../auth/auth';

const nav = [
  { to: '/approvals', label: 'Review queue' },
  { to: '/listings', label: 'Listings in review' },
];

export function Layout() {
  const { signOut } = useAuth();
  const me = useMe();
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
            {nav.map((n) => (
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
