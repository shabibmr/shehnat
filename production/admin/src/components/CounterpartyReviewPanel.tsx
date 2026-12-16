import type {ListingDetail} from '../api/endpoints';
import {useCountryName} from '../api/reference';
import {counterpartyReview} from '../lib/counterpartyReview';
import {Card,Empty} from './ui';
export function CounterpartyReviewPanel({detail,reviewRevision}:{detail:ListingDetail;reviewRevision:number}){
 const countryName=useCountryName(),packet=counterpartyReview(detail,reviewRevision);
 return <Card title="Buyer and supplier review"><p className="muted">Read-only submitted identities and listing evidence index for this review. Neither a recorded name nor a clean file proves counterparty identity or trading eligibility. Verification and resale approvals require separate approved evidence and decision commands.</p>{!packet?<Empty>Current submitted revision is not available for counterparty review.</Empty>:<>{([{label:'Buyer',rows:packet.buyers},{label:'Supplier',rows:packet.suppliers}]).map(group=><section key={group.label}><h3>{group.label}</h3>{group.rows.length?<ul className="list">{group.rows.map((p,i)=><li key={i}>{p.counterparty_name?.trim()||'Name not supplied'} · {p.country_id?countryName(p.country_id):'Country not supplied'}</li>)}</ul>:<Empty>No {group.label.toLowerCase()} recorded in this revision.</Empty>}</section>)}<p>Listing-level evidence references: {packet.evidenceCount}. {packet.purposes.length?packet.purposes.join(', '):'No purposes projected.'} Evidence is not linked to an individual counterparty by this view. Use the existing authorized evidence panel to inspect available files.</p></>}</Card>;
}
