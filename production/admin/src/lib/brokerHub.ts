import type { BrokerOverview } from '../api/dealBrokers';
import { humanize } from './format';

const listingStatuses = ['in_review', 'returned', 'rejected', 'awaiting_terms', 'approved', 'live', 'withdrawn', 'cancelled', 'completed'];

/** A count or an amount of money. `null` means the server could not compute it. */
export type HubRow = { label: string; to: string } & ({ count: number | null } | { cents: string | null });
export type HubSection = { title: string; note?: string; rows: HubRow[] };

/** The Broker Hub's tiles, shared by the screen and its export. Each row opens the list behind its number. */
export function brokerHubSections(h: BrokerOverview): HubSection[] {
  const brokerRow = (status: 'active' | 'suspended' | 'revoked'): HubRow =>
    ({ label: humanize(status), count: h.brokers?.[status] ?? null, to: `/deal-brokers?status=${status}` });
  const active = '/deal-brokers?status=active', funding = '/opportunities/funding';
  return [
    {
      title: 'Waiting for approval',
      note: 'Every pending request. The queue shows the ones you can review.',
      rows: [
        { label: 'Broker registrations', count: h.pendingRegistrations, to: '/brokers/approvals?type=manager_registration' },
        { label: 'Listing reviews', count: h.pendingListingReviews, to: '/brokers/approvals?type=listing_review' },
      ],
    },
    {
      title: 'Deal Brokers by role status',
      rows: [
        brokerRow('active'), brokerRow('suspended'), brokerRow('revoked'),
        { label: 'Exposure limit, active brokers', cents: h.exposure?.limitCents ?? null, to: active },
        { label: 'Exposure used, active brokers', cents: h.exposure?.usedCents ?? null, to: active },
      ],
    },
    {
      title: 'Opportunities by status',
      rows: listingStatuses.map((status) => ({
        label: humanize(status),
        count: h.listingsByStatus ? h.listingsByStatus[status] ?? 0 : null,
        to: `/opportunities/all?status=${status}`,
      })),
    },
    {
      title: 'Funding and live deals',
      rows: [
        { label: 'Approved and live deals', count: h.activeDeals?.count ?? null, to: funding },
        { label: 'Funding target', cents: h.activeDeals?.targetCents ?? null, to: funding },
        { label: 'Funded', cents: h.activeDeals?.fundedCents ?? null, to: funding },
        { label: 'Broker contributions on live deals', cents: h.brokerContributionsCents, to: funding },
      ],
    },
    { title: 'Shipments', rows: [{ label: 'Late shipments', count: h.lateShipments, to: '/shipments?lateOnly=true' }] },
  ];
}
