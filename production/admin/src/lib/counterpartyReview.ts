import type {ListingDetail} from '../api/endpoints';
export function counterpartyReview(detail:ListingDetail,reviewRevision:number){
 if(!detail.plan||detail.plan.revision!==reviewRevision||detail.listing.current_revision!==reviewRevision)return null;
 const parties=detail.parties??[],evidence=detail.evidence??[];
 return {buyers:parties.filter(p=>p.role_code==='buyer'),suppliers:parties.filter(p=>p.role_code==='supplier'),evidenceCount:evidence.length,purposes:[...new Set(evidence.map(e=>e.purpose))]};
}
