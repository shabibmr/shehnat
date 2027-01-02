import type {ReactNode} from 'react';
import {useQuery} from '@tanstack/react-query';
import {Link} from 'react-router';
import {deals,type Deal} from '../api/deals';
import {dateTime,humanize,usd} from '../lib/format';
import {PagedList} from './PagedList';
import {Card,Empty,ErrorNote,Loading} from './ui';
import '../styles/deals.css';

export const useDeal=(id:string,enabled=true)=>useQuery({queryKey:['deal',id],queryFn:()=>deals.deal(id),enabled,retry:false});
export function Rows({rows}:{rows:[string,ReactNode][]}){
 return <dl className="details">{rows.map(([label,value])=><div className="details-row" key={label}><dt>{label}</dt><dd>{value}</dd></div>)}</dl>;
}
const entryKinds:Record<string,string>={listing_manager_funding:'Broker contribution',listing_investor_funding:'Investor contribution',listing_treasury_funding:'Treasury contribution',
 listing_contribution_refund:'Contribution refunded',shipment_expense_payment:'Expense paid',shipment_sale_receipt:'Sale receipt',settlement_v11_distribution:'Payout'};
// A party name is shown as it is; only an account code such as platform_revenue is made readable.
const otherSide=(name:string|null,sides:number)=>name===null?`${sides} accounts`:/^[a-z_]+$/.test(name)?humanize(name):name;

export function FundingCard({deal,onShipment=false}:{deal:Deal;onShipment?:boolean}){
 const shipment=deal.shipments[0];
 return <Card title="Funding">
  <Rows rows={[['Target',usd(deal.targetCents)],['Funded',usd(deal.fundedCents)],['Remaining',usd(deal.remainingCents)],['From the Broker',`${usd(deal.brokerCents)} of ${usd(deal.brokerDueCents)}`],
   ['From investors',usd(deal.investorCents)],['From Treasury',usd(deal.treasuryCents)]]}/>
  {shipment?.opened?<p>Fully funded. Shipment opened {dateTime(shipment.openedAt)}.{!onShipment&&<> <Link to={`/shipments/${deal.id}`}>Open the shipment</Link></>}</p>
   :deal.status==='live'?<p className="muted">It becomes a shipment when it is fully funded.</p>:null}
 </Card>;
}
export function EscrowCard({deal}:{deal:Deal}){
 return <Card title="Escrow account">
  {deal.escrow?<><Rows rows={[['Account',<span className="mono">{deal.escrow.code}</span>],['Opened',dateTime(deal.escrow.openedAt)],['Money in',usd(deal.escrow.inCents)],['Money out',usd(deal.escrow.outCents)],['Balance',<strong>{usd(deal.escrow.balanceCents)}</strong>]]}/>
   <PagedList name="deal-escrow" filters={{id:deal.id}} load={cursor=>deals.escrow(deal.id,cursor)} empty="No money has moved yet." head={['Date','Entry','From or to','Amount','Balance']}
    row={e=><><td>{dateTime(e.postedAt)}</td><td>{entryKinds[e.kind]??humanize(e.kind)}</td><td className="deal-name"><bdi>{otherSide(e.otherSide,e.otherSides)}</bdi></td><td className="num"><bdi>{usd(e.amountCents)}</bdi></td><td className="num"><bdi>{usd(e.balanceCents)}</bdi></td></>}/></>
   :<Empty>The escrow account opens when the opportunity is approved.</Empty>}
 </Card>;
}
/** Funding and escrow for the staff who may see every deal. */
export function DealMoney({id}:{id:string}){
 const q=useDeal(id);
 if(q.isPending)return <Loading/>;
 if(q.error)return <ErrorNote error={q.error}/>;
 return <><FundingCard deal={q.data}/><EscrowCard deal={q.data}/></>;
}
