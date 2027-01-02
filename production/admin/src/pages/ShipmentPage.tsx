import {useQuery} from '@tanstack/react-query';
import {Link,useParams,useSearchParams} from 'react-router';
import {api} from '../api/endpoints';
import {EscrowCard,FundingCard,useDeal} from '../components/DealEscrow';
import {PayoutPanel} from '../components/PayoutPanel';
import {ShipmentOperations} from '../components/ShipmentOperations';
import {Empty,ErrorNote,Loading,Page,Status} from '../components/ui';
import {SalesWorkspace} from './SalesProceedsPage';

const tabs=[['tracking','Tracking'],['sales','Sales and receipts'],['escrow','Escrow'],['payout','Payout']] as const;

/** One fully funded opportunity from goods to payout. The address holds the listing id: one shipment per opportunity. */
export function ShipmentPage(){
 const {id=''}=useParams(),[params]=useSearchParams(),tab=tabs.find(([key])=>key===params.get('tab'))?.[0]??'tracking';
 const q=useDeal(id),plan=useQuery({queryKey:['staff-listing',id],queryFn:()=>api.staffListing(id),enabled:tab==='tracking'});
 const deal=q.data,shipment=deal?.shipments[0];
 return <Page title={deal?`Shipment: ${deal.name}`:'Shipment'} actions={<><Link className="btn btn-secondary" to={`/listings/${id}`}>Opportunity</Link><Link className="btn btn-secondary" to="/shipments">All shipments</Link></>}>
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:!deal||!shipment?<Empty>This opportunity has no approved shipment plan.</Empty>:<>
   <p><span className="mono">{deal.listingNumber}</span> · <bdi>{deal.brokerName}</bdi> · <Status value={deal.status}/>{shipment.opened&&<> · {shipment.stageName}</>}</p>
   {!shipment.opened&&<p role="status">This is not a shipment yet. It opens when the opportunity is fully funded and shipment operations are switched on.</p>}
   <nav className="investor-tabs" aria-label="Shipment">{tabs.map(([key,label])=><Link key={key} to={`?tab=${key}`} className="btn btn-secondary" aria-current={key===tab?'page':undefined}>{label}</Link>)}</nav>
   {tab==='tracking'&&(plan.isPending?<Loading/>:plan.error?<ErrorNote error={plan.error}/>:plan.data.shipments?.map(x=><ShipmentOperations key={x.id} shipment={x} initiallyOpen/>))}
   {tab==='sales'&&<SalesWorkspace key={shipment.id} deal={{listing:deal.id,shipment:shipment.id,name:`${deal.listingNumber} · ${deal.name} · ${shipment.name}`}}/>}
   {tab==='escrow'&&<><FundingCard deal={deal} onShipment/><EscrowCard deal={deal}/></>}
   {tab==='payout'&&<PayoutPanel id={deal.id}/>}
  </>}
 </Page>;
}
