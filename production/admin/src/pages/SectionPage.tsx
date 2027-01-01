import type { ReactNode } from 'react';
import { Link, useOutletContext } from 'react-router';
import type { NavSection } from '../lib/adminNavigation';
import { Card, Empty, Page } from '../components/ui';

export type AdminContext = { pending: boolean; sections: NavSection[]; ownerRole: boolean };
export const useAdmin = () => useOutletContext<AdminContext>();

/** A section's landing page: its screens, any extra content, and what is still missing. */
export function SectionPage({ to, children }: { to: string; children?: ReactNode }) {
  const section = useAdmin().sections.find((s) => s.to === to);
  if (!section) return null;
  return (
    <Page title={section.label}>
      {section.items.length > 0 && (
        <Card title="Screens">
          <ul className="list">
            {section.items.map((item) => (
              <li key={item.to}>
                <Link to={item.to}>{item.label}</Link>
              </li>
            ))}
          </ul>
        </Card>
      )}
      {!section.items.length && !children && <Empty>No screens are available to your account here.</Empty>}
      {children}
      {section.missing && (
        <Card title="Not built yet">
          <ul className="list">
            {section.missing.map((text) => (
              <li key={text}>{text}</li>
            ))}
          </ul>
        </Card>
      )}
    </Page>
  );
}
