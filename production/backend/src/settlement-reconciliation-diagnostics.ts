import type {PoolClient} from 'pg';
/** Draft inconsistencies are diagnostics, not posted financial discrepancies. */
export async function readSettlementReconciliationDiagnostics(c:Pick<PoolClient,'query'>,limit:number,after?:{settlement_id:string;settlement_version_id:string|null;reason:string}){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 const {rows}=await c.query<{settlement_id:string;settlement_version_id:string|null;status:string;reason:string}>(`WITH findings AS (
 SELECT s.id settlement_id,v.id settlement_version_id,s.status,'draft_allocation_totals_incomplete' reason FROM public.settlements s JOIN public.settlement_versions v ON v.settlement_id=s.id JOIN public.settlement_validation a ON a.settlement_version_id=v.id WHERE s.status='draft' AND v.revision=s.current_revision AND NOT (a.allocation_totals_match AND a.distribution_total_matches AND a.category_totals_match)
 UNION ALL SELECT s.id,NULL::uuid,s.status,'missing_current_revision' FROM public.settlements s WHERE s.current_revision>0 AND NOT EXISTS(SELECT 1 FROM public.settlement_versions v WHERE v.settlement_id=s.id AND v.revision=s.current_revision)
 UNION ALL SELECT s.id,s.approved_version_id,s.status,'posting_requires_separate_acceptance' FROM public.settlements s WHERE s.status='posted'
 ) SELECT * FROM findings ${after?'WHERE (settlement_id,coalesce(settlement_version_id,\'00000000-0000-0000-0000-000000000000\'::uuid),reason COLLATE "C")>($2::uuid,coalesce($3::uuid,\'00000000-0000-0000-0000-000000000000\'::uuid),$4::text COLLATE "C")':''} ORDER BY settlement_id,coalesce(settlement_version_id,'00000000-0000-0000-0000-000000000000'::uuid),reason COLLATE "C" LIMIT $1`,after?[limit+1,after.settlement_id,after.settlement_version_id,after.reason]:[limit+1]);
 return {exceptions:rows.slice(0,limit),truncated:rows.length>limit,postingCertified:false,coverage:'draft_diagnostics_only'};
}
