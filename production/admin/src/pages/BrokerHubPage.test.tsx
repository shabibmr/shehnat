import { describe, expect, it, vi } from 'vitest';
import { renderToStaticMarkup } from 'react-dom/server';
import { MemoryRouter } from 'react-router';
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { BrokerHubPage } from './BrokerHubPage';
import { decodeOverview, type BrokerOverview } from '../api/dealBrokers';
import { brokerHubSections } from '../lib/brokerHub';

const me = { id: 'staff', canReopenRegistrations: true };
vi.mock('../auth/auth', () => ({ useMe: () => me }));
vi.mock('./SectionPage', () => ({ SectionPage: ({ children }: { children: React.ReactNode }) => <>{children}</> }));

const overview: BrokerOverview = {
  asOf: '2027-01-02T10:00:00+00:00', brokers: { active: 7, suspended: 2, revoked: 1 }, pendingRegistrations: 3, pendingListingReviews: 4,
  listingsByStatus: { live: 5, in_review: 4 }, activeDeals: { count: 6, targetCents: '100001', fundedCents: '45000' },
  exposure: { limitCents: '150000000', usedCents: '42000000' }, brokerContributionsCents: '20001', lateShipments: 1,
};

function render(data: BrokerOverview, owner = true) {
  me.canReopenRegistrations = owner;
  const client = new QueryClient({ defaultOptions: { queries: { retry: false, staleTime: Infinity } } });
  client.setQueryData(['broker-hub', 'staff'], data);
  return renderToStaticMarkup(<QueryClientProvider client={client}><MemoryRouter><BrokerHubPage /></MemoryRouter></QueryClientProvider>);
}

describe('Broker Hub', () => {
  it('opens the matching filtered list from every number', () => {
    const html = render(overview);
    for (const to of ['/brokers/approvals?type=manager_registration', '/brokers/approvals?type=listing_review', '/deal-brokers?status=suspended',
      '/opportunities/all?status=in_review', '/opportunities/funding', '/shipments?lateOnly=true']) expect(html).toContain(`href="${to}"`);
    for (const text of ['USD 1,500,000.00', 'USD 420,000.00', 'USD 1,000.01', 'USD 450.00', 'USD 200.01']) expect(html).toContain(text);
    // A status with no listings is a real zero.
    expect(brokerHubSections(overview)[2]!.rows.find((r) => r.label === 'Rejected')).toMatchObject({ count: 0 });
  });
  it('says Unavailable, not zero, for a tile the server could not compute', () => {
    const html = render({ ...overview, activeDeals: null, brokers: null, listingsByStatus: null, lateShipments: null });
    expect(html.match(/Unavailable/g)).toHaveLength(3 + 9 + 3 + 1);
  });
  it('shows no numbers to anyone but the owner', () => {
    const html = render(overview, false);
    expect(html).toContain('The Broker Hub is for the owner only.');
    expect(html).not.toContain('USD');
  });
  it('rejects a malformed answer and accepts null tiles', () => {
    expect(decodeOverview({ ...overview, exposure: null }).exposure).toBeNull();
    for (const bad of [{ lateShipments: -1 }, { brokerContributionsCents: 20001 }, { activeDeals: { count: 1 } }, { brokers: undefined }, { listingsByStatus: { live: '5' } }])
      expect(() => decodeOverview({ ...overview, ...bad })).toThrow();
  });
});
