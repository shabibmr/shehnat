import type {ListingDetail} from '../api/endpoints';
export function counterpartyReview(detail:ListingDetail,reviewRevision:number){
 if(!detail.plan||detail.plan.revision!==reviewRevision||detail.listing.current_revision!==reviewRevision)return null;
 const parties=detail.parties??[],evidence=detail.evidence??[];
 return {buyers:parties.filter(p=>p.role_code==='buyer'),suppliers:parties.filter(p=>p.role_code==='supplier'),evidenceCount:evidence.length,purposes:[...new Set(evidence.map(e=>e.purpose))]};
}

/** Read-only gaps in the submitted identity projection; never a verification result. */
export function counterpartyReviewGaps(packet: NonNullable<ReturnType<typeof counterpartyReview>>): string[] {
 const gaps: string[] = [];
 for (const [label, rows] of [['Buyer', packet.buyers], ['Supplier', packet.suppliers]] as const) {
  if (!rows.length) { gaps.push(`${label} identity not supplied`); continue; }
  if (rows.some(p => !p.counterparty_name?.trim())) gaps.push(`${label} name not supplied`);
  if (rows.some(p => !p.country_id)) gaps.push(`${label} country not supplied`);
 }
 if (packet.evidenceCount === 0) gaps.push('No listing evidence references supplied');
 return gaps;
}
