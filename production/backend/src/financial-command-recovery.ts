import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const keyPattern=/^[A-Za-z0-9_.:-]{1,100}$/;
const salesKinds=new Set(['invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision']);
const overrunKinds=new Set(['proposal','decision']);
type JournalIntent={family:'sales'|'overrun';actorId:string;commandKey:string;kind:string;targetId:string;payload:Record<string,unknown>};
type JournalRow={id:string;kind:string;target_id:string;payload_matches:boolean;version:number;outcome:unknown;completed_at:string|null};
function object(value:unknown):value is Record<string,unknown>{return !!value&&typeof value==='object'&&!Array.isArray(value)}
/** Operator connection only; never expose raw journal access to an API runtime.
 * Exact lookup of an existing actor-owned command. No prepare, execute, retry or abandon.
 * A missing record is not proof that an earlier request failed or cannot still commit. */
export async function recoverFinancialCommand(pool:Pick<Pool,'query'>,intent:JournalIntent){
 if(!intent||!uuid.test(intent.actorId)||!uuid.test(intent.targetId)||!keyPattern.test(intent.commandKey)||!object(intent.payload)||
    !(intent.family==='sales'?salesKinds.has(intent.kind):intent.family==='overrun'&&overrunKinds.has(intent.kind)))throw Error('invalid command identity');
 const payload=JSON.stringify(intent.payload);
 if(!payload||Buffer.byteLength(payload,'utf8')>16384)throw Error('invalid command payload');
 // Use the original SQL normalization for sales. Overrun preparation compares exact JSONB.
 // Select by actor and key, then reauthorize the actual stored kind and target before returning anything.
 const sales=intent.family==='sales';
 const sql=sales?`SELECT j.id,j.kind,j.target_id,j.version,j.outcome,j.completed_at::text,
  j.payload=public.sales_canonical_payload($3::jsonb) payload_matches
  FROM public.sales_command_journal j WHERE j.actor_id=$1 AND j.command_key=$2
  AND public.sales_command_access(j.actor_id,j.kind,j.target_id) IS TRUE`:
 `SELECT j.id,j.kind,j.target_id,j.version,j.outcome,j.completed_at::text,j.payload=$3::jsonb payload_matches
 FROM public.overrun_command_journal j
 WHERE j.actor_id=$1 AND j.command_key=$2 AND (
 (j.kind='proposal' AND (public.overrun_staff_capabilities(j.actor_id)->>'operations')::boolean IS TRUE
 AND EXISTS(SELECT 1 FROM public.shipment_expenses e WHERE e.id=j.target_id))
 OR (j.kind='decision' AND (public.overrun_staff_capabilities(j.actor_id)->>'finance')::boolean IS TRUE
 AND EXISTS(SELECT 1 FROM public.expense_overrun_requests o JOIN public.shipment_expenses e ON e.id=o.expense_id
 WHERE o.id=j.target_id AND j.actor_id<>o.requested_by AND j.actor_id<>e.created_by)))`;
 const {rows}=await pool.query<JournalRow>(sql,[intent.actorId,intent.commandKey,payload]);
 if(!rows.length)return {state:'unresolved' as const,commandId:null,outcome:null,executionAuthorized:false as const};
 const row=rows[0];
 if(rows.length!==1||!row||!uuid.test(row.id)||row.kind!==intent.kind||row.target_id!==intent.targetId||row.payload_matches!==true)throw Error('command evidence conflict');
 if(row.version===1&&row.outcome===null&&row.completed_at===null)return {state:'prepared' as const,commandId:row.id,outcome:null,executionAuthorized:false as const};
 if(row.version!==2||!object(row.outcome)||typeof row.completed_at!=='string'||!Number.isFinite(Date.parse(row.completed_at)))throw Error('invalid command outcome evidence');
 // Completed means the original command outcome is persisted, not that money moved.
 // Reconciliation-required and other non-financial outcomes are returned unchanged.
 return {state:row.outcome.status==='abandoned'?'abandoned' as const:'recorded' as const,commandId:row.id,outcome:row.outcome,executionAuthorized:false as const};
}

type TreasuryIntent={actorId:string;requestId:string;listingId:string;listingVersionId:string;amountCents:string};
type TreasuryRow={contribution_id:string;journal_id:string;evidence_matches:boolean};
/** Recover original Treasury executor and exact journal movement using existing durable
 * records. This is historical evidence, not current exposure, approval-version proof or replay permission. */
export async function recoverTreasuryExecution(pool:Pick<Pool,'query'>,intent:TreasuryIntent){
 if(!intent||![intent.actorId,intent.requestId,intent.listingId,intent.listingVersionId].every(x=>typeof x==='string'&&uuid.test(x))||
 typeof intent.amountCents!=='string'||!/^[1-9][0-9]{0,9}$/.test(intent.amountCents))throw Error('invalid treasury intent');
 const {rows}=await pool.query<TreasuryRow>(`SELECT c.id contribution_id,t.id journal_id,
 (f.listing_id=$3::uuid AND f.listing_version_id=$4::uuid AND f.amount_cents=$5::bigint
 AND c.listing_id=f.listing_id AND c.listing_version_id=f.listing_version_id AND c.source='treasury'
 AND c.amount_cents=f.amount_cents AND c.created_by=$1::uuid AND t.created_by=$1::uuid
 AND a.kind='treasury' AND a.party_id IS NULL AND a.listing_id IS NULL
 AND esc.kind='escrow' AND esc.listing_id=f.listing_id
 AND t.status='posted' AND t.kind='listing_treasury_funding' AND t.reference=f.id::text
 AND t.idempotency_key='treasury:'||f.id::text AND t.reverses_transaction_id IS NULL
 AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=a.id AND e.amount_cents=-f.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=esc.id AND e.amount_cents=f.amount_cents)
 AND (SELECT count(*) FROM public.audit_logs x WHERE x.actor_id=$1 AND x.action='treasury.execute' AND x.entity_type='funding_request' AND x.entity_id=f.id)=1
 AND f.requested_by<>$1::uuid) evidence_matches
 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id
 JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id JOIN public.ledger_accounts a ON a.id=c.source_account_id
 JOIN public.ledger_accounts esc ON esc.listing_id=f.listing_id AND esc.kind='escrow'
 WHERE f.id=$2 AND f.request_type='overdue_fill' AND f.status='executed' AND c.created_by=$1
 AND (public.overrun_staff_capabilities($1)->>'finance')::boolean IS TRUE`,
 [intent.actorId,intent.requestId,intent.listingId,intent.listingVersionId,intent.amountCents]);
 if(!rows.length)return {state:'unresolved' as const,contributionId:null,journalId:null,approvalVersionVerified:false as const,executionAuthorized:false as const};
 const row=rows[0];
 if(rows.length!==1||!row||row.evidence_matches!==true||!uuid.test(row.contribution_id)||!uuid.test(row.journal_id))throw Error('treasury execution evidence conflict');
 return {state:'recorded' as const,contributionId:row.contribution_id,journalId:row.journal_id,approvalVersionVerified:false as const,executionAuthorized:false as const};
}
