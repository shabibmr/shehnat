import type { ReactNode } from 'react';
import type { ListingDetail, Shipment } from '../api/endpoints';
import { useCategoryName, useCountryName } from '../api/reference';
import { humanize, usd } from '../lib/format';
import { Card, Empty, Status } from './ui';

function Row({ label, children }: { label: string; children: ReactNode }) {
  return (
    <div className="details-row">
      <dt>{label}</dt>
      <dd>{children}</dd>
    </div>
  );
}

function pct(v: string | null | undefined): string {
  if (v === null || v === undefined || v === '') return '—';
  const n = Number(v);
  return Number.isFinite(n) ? `${n}%` : '—';
}

const partyRoles: Record<string, string> = { manager: 'Deal Broker', buyer: 'Buyer', supplier: 'Supplier' };
const stepOwners: Record<string, string> = { manager: 'Deal Broker', operations: 'Operations' };

// The Listing as a reviewer needs to see it: terms, parties, totals and each
// Shipment's goods and Step plan. Figures are the server's, never recalculated here.
export function ListingPlanView({ detail }: { detail: ListingDetail }) {
  const countryName = useCountryName();
  const categoryName = useCategoryName();
  const { listing, plan, shipments = [], parties = [], totals } = detail;

  if (!plan) return <Empty>This listing has no submitted plan yet.</Empty>;

  return (
    <>
      <div className="grid-2">
        <Card title="Terms">
          <dl className="details">
            <Row label="Listing">
              <span className="mono">{listing.listing_number}</span> · revision {plan.revision}
            </Row>
            <Row label="Status"><Status value={listing.status} /></Row>
            <Row label="Name">{plan.name}</Row>
            <Row label="Category">{categoryName(plan.category_id)}</Row>
            <Row label="Route">
              {countryName(plan.origin_country_id)} → {countryName(plan.destination_country_id)}
            </Row>
            {(plan.loading_port_name || plan.discharge_port_name) && (
              <Row label="Ports">
                {plan.loading_port_name ?? 'Not set'} → {plan.discharge_port_name ?? 'Not set'}
              </Row>
            )}
            <Row label="Funding target">{usd(plan.funding_target_cents)}</Row>
            <Row label="Expected sale">{usd(plan.expected_sale_cents)}</Row>
            <Row label="Deal Broker deposit">{pct(plan.manager_capital_pct)} of the funding target</Row>
            <Row label="Investor share">{pct(plan.investor_profit_pct)} of net profit</Row>
            <Row label="Minimum investment">{usd(plan.minimum_investment_cents)}</Row>
            <Row label="Cycle">{plan.cycle_days} days</Row>
            <Row label="Product certificate">{plan.product_certificate ?? '—'}</Row>
          </dl>
        </Card>
        <Card title="Parties and totals">
          <dl className="details">
            {parties.length ? (
              parties.map((p, i) => (
                <Row key={i} label={partyRoles[p.role_code] ?? humanize(p.role_code)}>
                  {p.counterparty_name ?? '—'} · {countryName(p.country_id)}
                </Row>
              ))
            ) : (
              <Row label="Parties">None recorded</Row>
            )}
            {totals && (
              <>
                <Row label="Plan total (goods + Step costs)">{usd(totals.calculated_target_cents)}</Row>
                <Row label="Plan expected sale">{usd(totals.calculated_sale_cents)}</Row>
                <Row label="Plan cycle">{totals.calculated_cycle_days} days</Row>
              </>
            )}
          </dl>
          {totals && totals.calculated_target_cents !== plan.funding_target_cents && (
            <div className="status status-warning">
              <span className="status-word">Check</span> The plan total does not equal the funding target.
            </div>
          )}
        </Card>
      </div>
      {shipments.map((s) => (
        <ShipmentCard key={s.id} shipment={s} />
      ))}
    </>
  );
}

function ShipmentCard({ shipment: s }: { shipment: Shipment }) {
  // A malformed response must not crash the review or be rounded/replaced with zero.
  const stepTotal = s.steps.every(st=>typeof st.planned_cost_cents==='string'&&/^[0-9]+$/.test(st.planned_cost_cents))
    ? s.steps.reduce((sum, st) => sum + BigInt(st.planned_cost_cents), 0n) : null;
  return (
    <Card title={`Shipment ${s.shipment_number}: ${s.name}`}>
      <dl className="details">
        <Row label="Planned start">{s.planned_start_days} days after full funding</Row>
        <Row label="Expected cost of goods">{usd(s.expected_goods_cost_cents)}</Row>
        <Row label="Planned Step costs">{usd(stepTotal)}{stepTotal===null&&<span role="status" className="muted"> · Invalid cost data</span>}</Row>
        <Row label="Expected sale price">{usd(s.expected_sale_cents)}</Row>
        <Row label="Container">{s.container_description ?? '—'}</Row>
        <Row label="Goods">
          {s.items.length
            ? s.items.map((it) => `${it.description} (${it.quantity} ${it.unit})${it.product_name ? ` · product list: ${it.product_name}` : ''}`).join('; ')
            : '—'}
        </Row>
      </dl>
      <div className="table-wrap">
        <table className="table">
          <caption className="visually-hidden">Step plan for shipment {s.shipment_number}</caption>
          <thead>
            <tr>
              <th scope="col">#</th>
              <th scope="col">Step</th>
              <th scope="col">Owner</th>
              <th scope="col" className="num">Duration</th>
              <th scope="col" className="num">Planned cost</th>
              <th scope="col">Stage</th>
              <th scope="col">Required documents</th>
            </tr>
          </thead>
          <tbody>
            {s.steps.map((st) => (
              <tr key={st.id}>
                <td>{st.sequence_no}</td>
                <td>
                  {st.name}
                  {st.verification_required && <span className="muted small"> · needs verification</span>}
                </td>
                <td>{stepOwners[st.owner_kind] ?? humanize(st.owner_kind)}</td>
                <td className="num">{st.planned_duration_days} days</td>
                <td className="num">{usd(st.planned_cost_cents)}</td>
                <td>{st.stage_no === null ? '—' : `Stage ${st.stage_no}`}</td>
                <td>
                  {st.requirements.length
                    ? st.requirements.map((r) => humanize(r.document_type) + (r.required ? '' : ' (optional)')).join(', ')
                    : '—'}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </Card>
  );
}
