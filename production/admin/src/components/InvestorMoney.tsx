import type { ReactNode } from 'react';
import { useQuery } from '@tanstack/react-query';
import { Link, NavLink, useParams } from 'react-router';
import { investorWallet, type InvestorWallet } from '../api/investors';
import { useMe } from '../auth/auth';
import { usd } from '../lib/format';
import { Empty, ErrorNote, Loading, Page } from './ui';

export function Rows({ rows }: { rows: [string, ReactNode][] }) {
  return (
    <dl className="details">
      {rows.map(([label, value]) => (
        <div className="details-row" key={label}>
          <dt>{label}</dt>
          <dd>{value === null || value === undefined || value === '' ? '—' : value}</dd>
        </div>
      ))}
    </dl>
  );
}

export function Table({ head, rows, empty }: { head: string[]; rows: { key: string; cells: ReactNode[] }[]; empty: string }) {
  if (!rows.length) return <Empty>{empty}</Empty>;
  return (
    <div className="table-wrap">
      <table className="table">
        <thead><tr>{head.map((h) => <th scope="col" key={h}>{h}</th>)}</tr></thead>
        <tbody>{rows.map((r) => <tr key={r.key}>{r.cells.map((c, i) => <td key={head[i]} style={typeof c === 'string' && /^[+-]?USD /.test(c) ? { whiteSpace: 'nowrap' } : undefined}>{c}</td>)}</tr>)}</tbody>
      </table>
    </div>
  );
}

export function InvestorTabs({ id }: { id: string }) {
  const money = useMe().permissions.includes('treasury.manage');
  const tab = (path: string, label: string) => <NavLink className="btn btn-secondary btn-sm" end to={`/investors/${id}${path}`}>{label}</NavLink>;
  return (
    <nav className="investor-tabs" aria-label="Investor">
      {tab('', 'Profile & KYC')}
      {money && <>{tab('/investments', 'Investments')}{tab('/transactions', 'Transactions')}{tab('/reports', 'Reports')}</>}
    </nav>
  );
}

/** The frame of every money page of one investor. The Wallet read also says whose page this is. */
export function InvestorMoneyPage({ title, children }: { title: string; children: (id: string, wallet: InvestorWallet) => ReactNode }) {
  const { id = '' } = useParams();
  const me = useMe();
  const allowed = me.permissions.includes('treasury.manage');
  const q = useQuery({ queryKey: ['investor-wallet', me.id, id], queryFn: () => investorWallet(id), enabled: allowed, retry: false });
  if (!allowed) return <Page title={title}><InvestorTabs id={id} /><Empty>Your role cannot see this.</Empty></Page>;
  return (
    <Page title={title} actions={q.data && <Link className="btn btn-primary" to={`/investments?investor=${id}`}>Add investment</Link>}>
      <p><Link to="/investors/directory">Back to the directory</Link></p>
      <InvestorTabs id={id} />
      {q.isPending ? <Loading /> : q.error ? <ErrorNote error={q.error} /> : (
        <>
          <p>
            <strong><bdi>{q.data.displayName}</bdi></strong> <bdi className="mono muted">{q.data.partyNumber}</bdi> · Wallet {usd(q.data.walletBalanceCents)}
            {q.data.heldCents !== '0' && <> · On hold {usd(q.data.heldCents)}</>}
          </p>
          {children(id, q.data)}
        </>
      )}
    </Page>
  );
}
