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

type WaiverRow=TreasuryRow&{approval_request_id:string;rule_version_id:string;terms_hash:string;rule_parameters_hash:string};
/** Recover a genuine historical shareholder stand-in funding command. Operator-only,
 * read-only, exact original executor and pinned approval identity. Not evidence
 * of settlement authorization, current shareholder eligibility or Reserve income. */
export async function recoverShareholderWaiverFunding(pool:Pick<Pool,'query'>,intent:TreasuryIntent){
 if(!intent||![intent.actorId,intent.requestId,intent.listingId,intent.listingVersionId].every(x=>typeof x==='string'&&uuid.test(x))||
 typeof intent.amountCents!=='string'||!/^[1-9][0-9]{0,9}$/.test(intent.amountCents))throw Error('invalid treasury intent');
 const {rows}=await pool.query<WaiverRow>(`SELECT c.id contribution_id,t.id journal_id,sh.approval_request_id,sh.rule_version_id,
 encode(sha256(convert_to(v.terms_snapshot::text,'UTF8')),'hex') terms_hash,
 encode(sha256(convert_to(r.parameters::text,'UTF8')),'hex') rule_parameters_hash,
 (f.listing_id=$3::uuid AND f.listing_version_id=$4::uuid AND f.amount_cents=$5::bigint
 AND c.listing_id=f.listing_id AND c.listing_version_id=f.listing_version_id AND c.source='treasury' AND c.party_id IS NULL
 AND c.amount_cents=f.amount_cents AND c.created_by=$1::uuid AND t.created_by=$1::uuid
 AND v.listing_id=f.listing_id AND v.financial_rule_version_id=sh.rule_version_id
 AND r.approved_at IS NOT NULL AND r.approved_by IS NOT NULL
 AND r.parameters->'shareholderShareBps'=to_jsonb(sh.shareholder_share_bps)
 AND r.parameters->'waiverStandInBps'=to_jsonb(sh.stand_in_bps)
 AND sh.stand_in_cents=f.amount_cents AND v.funding_target_cents::numeric*sh.stand_in_bps=f.amount_cents::numeric*10000
 AND sh.buyer_party_id IS NOT NULL AND sh.approved_by=$1::uuid AND sh.waiver_authorized_by=f.requested_by
 AND sh.waiver_authorized_by<>sh.approved_by AND sh.waiver_reason=f.reason
 AND f.approval_request_id=sh.approval_request_id
 AND ar.status='approved' AND ar.subject_type='listing_review' AND ar.requested_by<>sh.approved_by
 AND subj.listing_version_id=v.id AND subj.subject_type='listing_review'
 AND EXISTS(SELECT 1 FROM public.approval_actions aa WHERE aa.request_id=ar.id AND aa.step_id=ar.current_step_id AND aa.actor_id=sh.approved_by AND aa.action='approve')
 AND a.code='platform:treasury' AND a.kind='treasury' AND a.party_id IS NULL AND a.listing_id IS NULL AND a.currency_code='USD'
 AND esc.kind='escrow' AND esc.listing_id=f.listing_id AND esc.party_id IS NULL AND esc.currency_code='USD'
 AND t.status='posted' AND t.kind='listing_treasury_funding' AND t.reference=f.id::text
 AND t.idempotency_key='waiver:'||v.id::text AND t.reverses_transaction_id IS NULL
 AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions x WHERE x.reverses_transaction_id=t.id AND x.status='posted')
 AND (SELECT count(*) FROM public.ledger_entries e WHERE e.transaction_id=t.id)=2
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=a.id AND e.amount_cents=-f.amount_cents)
 AND EXISTS(SELECT 1 FROM public.ledger_entries e WHERE e.transaction_id=t.id AND e.account_id=esc.id AND e.amount_cents=f.amount_cents)
 AND (SELECT count(*) FROM public.audit_logs x WHERE x.actor_id=$1 AND x.action='listing.waiver_funded' AND x.entity_type='contribution' AND x.entity_id=c.id
 AND x.details->>'listingId'=f.listing_id::text AND x.details->>'journalId'=t.id::text AND x.details->>'fundingRequestId'=f.id::text)=1) evidence_matches
 FROM public.funding_requests f JOIN public.contributions c ON c.funding_request_id=f.id
 LEFT JOIN public.ledger_transactions t ON t.id=c.ledger_transaction_id
 LEFT JOIN public.ledger_accounts a ON a.id=c.source_account_id
 LEFT JOIN public.ledger_accounts esc ON esc.listing_id=f.listing_id AND esc.kind='escrow'
 LEFT JOIN public.listing_versions v ON v.id=f.listing_version_id
 LEFT JOIN public.listing_shareholder_approvals sh ON sh.listing_version_id=v.id
 LEFT JOIN public.financial_rule_versions r ON r.id=sh.rule_version_id
 LEFT JOIN public.approval_requests ar ON ar.id=sh.approval_request_id
 LEFT JOIN public.approval_subjects subj ON subj.id=ar.subject_id
 WHERE f.id=$2 AND f.request_type='waiver_stand_in' AND f.status='executed' AND c.created_by=$1
 AND public.treasury_staff($1) AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage')`,
 [intent.actorId,intent.requestId,intent.listingId,intent.listingVersionId,intent.amountCents]);
 if(!rows.length)return {state:'unresolved' as const,receipt:null,executionAuthorized:false as const};
 const row=rows[0],hash=/^[0-9a-f]{64}$/;
 if(rows.length!==1||!row||row.evidence_matches!==true||![row.contribution_id,row.journal_id,row.approval_request_id,row.rule_version_id].every(x=>typeof x==='string'&&uuid.test(x))
 ||!hash.test(row.terms_hash)||!hash.test(row.rule_parameters_hash))throw Error('shareholder waiver funding evidence conflict');
 return {state:'recorded' as const,receipt:{contributionId:row.contribution_id,journalId:row.journal_id,approvalRequestId:row.approval_request_id,
 ruleVersionId:row.rule_version_id,termsHash:row.terms_hash,ruleParametersHash:row.rule_parameters_hash},executionAuthorized:false as const};
}

type ReserveTransferIntent={actorId:string;requestId:string;planHash:string;approvalReason:string};
type ReserveTransferOutcome={requestId:string;planHash:string;amountCents:string;approvedBy:string;journalId:string;executedAt:string;executionRecorded:true};
type ReserveTransferRow={evidence_matches:boolean;outcome:ReserveTransferOutcome};
/** Historical operator-only discovery, independent of the execution gate.
 * Absence or lack of current owner authority is unresolved, never failure,
 * abandonment or permission to replay. Reuse the original receipt validator. */
export async function recoverReserveTransferExecution(pool:Pick<Pool,'query'>,intent:ReserveTransferIntent){
 if(!intent||typeof intent.actorId!=='string'||!uuid.test(intent.actorId)||typeof intent.requestId!=='string'||!uuid.test(intent.requestId)||
 typeof intent.planHash!=='string'||!/^[0-9a-f]{64}$/.test(intent.planHash)||typeof intent.approvalReason!=='string'||
 intent.approvalReason.includes('\u0000')||[...intent.approvalReason.replace(/^ +| +$/g,'')].length<1||[...intent.approvalReason.replace(/^ +| +$/g,'')].length>1000)
 throw Error('invalid Reserve transfer outcome identity');
 const {rows}=await pool.query<ReserveTransferRow>(`SELECT
 (e.plan_hash=$3::text AND e.approval_reason=btrim($4::text)
 AND req.plan_hash=public.v11_reserve_transfer_hash(req.id,req.maker_id,req.source_account_id,req.destination_account_id,req.amount_cents,req.reason)
 AND EXISTS(SELECT 1 FROM public.ledger_accounts a WHERE a.id=req.source_account_id AND a.code='platform:reserve' AND a.kind='reserve' AND a.party_id IS NULL AND a.listing_id IS NULL AND a.currency_code='USD')
 AND EXISTS(SELECT 1 FROM public.ledger_accounts a WHERE a.id=req.destination_account_id AND a.code='platform:treasury' AND a.kind='treasury' AND a.party_id IS NULL AND a.listing_id IS NULL AND a.currency_code='USD')
 AND (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=e.approved_by AND a.action='reserve_transfer.approve_execute' AND a.entity_type='reserve_transfer' AND a.entity_id=req.id
 AND a.details=jsonb_build_object('planHash',req.plan_hash,'makerId',req.maker_id,'amountCents',req.amount_cents::text,'journalId',e.journal_id,'reason',e.approval_reason))=1) evidence_matches,
 public.assert_v11_reserve_transfer_execution(e) journal_verified,
 jsonb_build_object('requestId',req.id,'planHash',req.plan_hash,'amountCents',req.amount_cents::text,
 'approvedBy',e.approved_by,'journalId',e.journal_id,'executedAt',e.executed_at,'executionRecorded',true) outcome
 FROM public.settlement_v11_reserve_transfer_executions e
 JOIN public.settlement_v11_reserve_transfer_requests req ON req.id=e.request_id
 WHERE e.request_id=$2 AND e.approved_by=$1
 AND public.common_is_owner($1) AND public.treasury_staff($1)
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage')`,
 [intent.actorId,intent.requestId,intent.planHash,intent.approvalReason]);
 if(!rows.length)return {state:'unresolved' as const,commandId:null,outcome:null,executionAuthorized:false as const};
 const row=rows[0],out=row?.outcome;
 if(rows.length!==1||row.evidence_matches!==true||!out||out.requestId!==intent.requestId||out.planHash!==intent.planHash||
 out.approvedBy!==intent.actorId||typeof out.journalId!=='string'||!uuid.test(out.journalId)||
 typeof out.amountCents!=='string'||!/^[1-9][0-9]{0,18}$/.test(out.amountCents)||BigInt(out.amountCents)>9223372036854775807n||
 typeof out.executedAt!=='string'||!Number.isFinite(Date.parse(out.executedAt))||out.executionRecorded!==true)
 throw Error('Reserve transfer outcome evidence conflict');
 return {state:'recorded' as const,commandId:out.requestId,outcome:out,executionAuthorized:false as const};
}

type CorrectionRecognitionIntent={actorId:string;adjustmentId:string;candidateHash:string;evidenceVersionId:string;approvalReason:string};
type CorrectionRecognitionOutcome={adjustmentId:string;candidateHash:string;decision:'recognize_recoverable';recognizedCents:string;recognizedAt:string;financialApproval:true;receivableRecognized:true;generalLedgerPosted:false;collectionAuthorized:false;postingAuthorized:false;offsetApplied:false};
type CorrectionRecognitionRow={evidence_matches:boolean;outcome:CorrectionRecognitionOutcome};
/** Original recognition receipt only, not a current outstanding balance,
 * general-ledger receivable, discharge, offset or collection instruction.
 * Operator read is independent of the recognition gate and never replays it. */
export async function recoverCorrectionRecognition(pool:Pick<Pool,'query'>,intent:CorrectionRecognitionIntent){
 if(!intent||![intent.actorId,intent.adjustmentId,intent.evidenceVersionId].every(x=>typeof x==='string'&&uuid.test(x))||
 typeof intent.candidateHash!=='string'||!/^[0-9a-f]{64}$/.test(intent.candidateHash)||typeof intent.approvalReason!=='string'||
 intent.approvalReason.includes('\u0000')||[...intent.approvalReason.replace(/^ +| +$/g,'')].length<1||[...intent.approvalReason.replace(/^ +| +$/g,'')].length>1000)
 throw Error('invalid correction recognition outcome identity');
 const {rows}=await pool.query<CorrectionRecognitionRow>(`SELECT
 (r.candidate_hash=$3::text AND r.evidence_version_id=$4::uuid AND r.approval_reason=btrim($5::text)
 AND c.candidate_hash=r.candidate_hash AND c.settlement_version_id=r.settlement_version_id AND c.beneficiary_party_id=r.beneficiary_party_id
 AND c.maker_id<>r.approved_by AND c.proposed_recoverable_cents=r.amount_cents AND c.proposed_additional_credit_cents=0
 AND c.candidate_hash=encode(sha256(convert_to(c.candidate::text,'UTF8')),'hex')
 AND c.source_hash=encode(sha256(convert_to(c.source::text,'UTF8')),'hex')
 AND c.candidate->>'assertedEvidenceHash'=r.evidence_sha256
 AND EXISTS(SELECT 1 FROM public.settlement_v11_correction_reviews v WHERE v.adjustment_id=c.adjustment_id
 AND v.candidate_hash=c.candidate_hash AND v.disposition='evidence_examined' AND v.reviewer_id<>c.maker_id)
 AND EXISTS(SELECT 1 FROM public.document_versions d WHERE d.id=r.evidence_version_id AND d.sha256::text=r.evidence_sha256)
 AND (SELECT count(*) FROM public.audit_logs a WHERE a.actor_id=r.approved_by
 AND a.action='settlement.correction.recoverable.approve' AND a.entity_type='settlement' AND a.entity_id=c.settlement_id
 AND a.details=jsonb_build_object('adjustmentId',r.adjustment_id,'candidateHash',r.candidate_hash,'evidenceVersionId',r.evidence_version_id,'amountCents',r.amount_cents::text))=1) evidence_matches,
 jsonb_build_object('adjustmentId',r.adjustment_id,'candidateHash',r.candidate_hash,'decision','recognize_recoverable',
 'recognizedCents',r.amount_cents::text,'recognizedAt',r.recognized_at,'financialApproval',true,
 'receivableRecognized',true,'generalLedgerPosted',false,'collectionAuthorized',false,'postingAuthorized',false,'offsetApplied',false) outcome
 FROM public.settlement_v11_recoverables r
 JOIN public.settlement_v11_correction_candidates c ON c.adjustment_id=r.adjustment_id
 WHERE r.adjustment_id=$2 AND r.approved_by=$1 AND public.treasury_staff($1)
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage')`,
 [intent.actorId,intent.adjustmentId,intent.candidateHash,intent.evidenceVersionId,intent.approvalReason]);
 if(!rows.length)return {state:'unresolved' as const,commandId:null,outcome:null,executionAuthorized:false as const};
 const row=rows[0],out=row?.outcome;
 if(rows.length!==1||row.evidence_matches!==true||!out||out.adjustmentId!==intent.adjustmentId||out.candidateHash!==intent.candidateHash||
 typeof out.recognizedCents!=='string'||!/^[1-9][0-9]{0,18}$/.test(out.recognizedCents)||BigInt(out.recognizedCents)>9223372036854775807n||
 typeof out.recognizedAt!=='string'||!Number.isFinite(Date.parse(out.recognizedAt))||out.decision!=='recognize_recoverable'||
 out.financialApproval!==true||out.receivableRecognized!==true||out.generalLedgerPosted!==false||out.collectionAuthorized!==false||
 out.postingAuthorized!==false||out.offsetApplied!==false)throw Error('correction recognition outcome evidence conflict');
 return {state:'recorded' as const,commandId:out.adjustmentId,outcome:out,executionAuthorized:false as const};
}

type LateRecoveryIntent={actorId:string;receiptId:string;candidateHash:string};
type LateRecoveryOutcome={receiptId:string;candidateHash:string;journalId:string;executedAt:string;executionRecorded:true;offsetApplied:false};
type LateRecoveryRow={evidence_matches:boolean;outcome:LateRecoveryOutcome};
/** Operator-only historical execution discovery. Validate the approved
 * digest and actual journal, not today's escrow balance. Source drift
 * or reversal fails closed. Never replay the monetary command. */
export async function recoverLateRecoveryExecution(pool:Pick<Pool,'query'>,intent:LateRecoveryIntent){
 if(!intent||![intent.actorId,intent.receiptId].every(x=>typeof x==='string'&&uuid.test(x))||
 typeof intent.candidateHash!=='string'||!/^[0-9a-f]{64}$/.test(intent.candidateHash))throw Error('invalid late recovery outcome identity');
 const {rows}=await pool.query<LateRecoveryRow>(`SELECT
 (x.candidate_hash=$3::text AND c.candidate_hash=x.candidate_hash AND a.candidate_hash=x.candidate_hash AND a.lines_hash=x.lines_hash
 AND c.maker_id<>a.approved_by AND c.maker_id<>x.executed_by
 AND c.candidate_hash=encode(sha256(convert_to(c.candidate::text,'UTF8')),'hex')
 AND c.candidate->>'originalSettlementId'=c.settlement_id::text
 AND c.candidate#>>'{receipt,receiptId}'=x.receipt_id::text
 AND c.candidate->'receipt'=public.v11_recovery_receipt_source(x.receipt_id)
 AND a.classification_attested=(jsonb_typeof(c.candidate->'classification')='object')
 AND j.status='posted' AND j.kind='settlement_late_recovery' AND j.created_by=x.executed_by
 AND j.reference=x.receipt_id::text AND j.idempotency_key='settlement-late-recovery:'||x.receipt_id::text
 AND j.reverses_transaction_id IS NULL
 AND NOT EXISTS(SELECT 1 FROM public.ledger_transactions z WHERE z.reverses_transaction_id=j.id AND z.status='posted')
 AND (SELECT encode(sha256(convert_to(jsonb_agg(jsonb_build_object('account_id',e.account_id,'amount_cents',e.amount_cents::text) ORDER BY e.account_id)::text,'UTF8')),'hex')
 FROM public.ledger_entries e WHERE e.transaction_id=j.id)=x.lines_hash
 AND (SELECT coalesce(sum(e.amount_cents::numeric),0) FROM public.ledger_entries e WHERE e.transaction_id=j.id)=0
 AND (SELECT count(*) FROM public.audit_logs l WHERE l.actor_id=a.approved_by AND l.action='settlement.late_recovery.approve'
 AND l.entity_type='settlement' AND l.entity_id=c.settlement_id AND l.details=jsonb_build_object('receiptId',x.receipt_id,'candidateHash',x.candidate_hash,'linesHash',x.lines_hash,'classificationAttested',a.classification_attested))=1
 AND (SELECT count(*) FROM public.audit_logs l WHERE l.actor_id=x.executed_by AND l.action='settlement.late_recovery.execute'
 AND l.entity_type='settlement' AND l.entity_id=c.settlement_id AND l.details=jsonb_build_object('receiptId',x.receipt_id,'candidateHash',x.candidate_hash,'journalId',x.journal_id))=1) evidence_matches,
 jsonb_build_object('receiptId',x.receipt_id,'candidateHash',x.candidate_hash,'journalId',x.journal_id,'executedAt',x.executed_at,'executionRecorded',true,'offsetApplied',false) outcome
 FROM public.settlement_v11_late_recovery_executions x
 LEFT JOIN public.settlement_v11_late_recovery_approvals a ON a.receipt_id=x.receipt_id
 LEFT JOIN public.settlement_v11_late_recovery_candidates c ON c.receipt_id=x.receipt_id
 LEFT JOIN public.ledger_transactions j ON j.id=x.journal_id
 WHERE x.receipt_id=$2 AND x.executed_by=$1 AND public.treasury_staff($1)
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage')`,
 [intent.actorId,intent.receiptId,intent.candidateHash]);
 if(!rows.length)return {state:'unresolved' as const,commandId:null,outcome:null,executionAuthorized:false as const};
 const row=rows[0],out=row?.outcome;
 if(rows.length!==1||row.evidence_matches!==true||!out||out.receiptId!==intent.receiptId||out.candidateHash!==intent.candidateHash||
 typeof out.journalId!=='string'||!uuid.test(out.journalId)||typeof out.executedAt!=='string'||!Number.isFinite(Date.parse(out.executedAt))||
 out.executionRecorded!==true||out.offsetApplied!==false)throw Error('late recovery outcome evidence conflict');
 return {state:'recorded' as const,commandId:out.receiptId,outcome:out,executionAuthorized:false as const};
}

type RetentionIntent={actorId:string;diagnosticId:string;candidateHash:string;reason:string};
type RetentionOutcome={listingId:string;diagnosticId:string;candidateHash:string;initialCents:string;authorizedAt:string;settlementApproved:false;postingAuthorized:false};
/** Historical authorization, not a current cash floor or permission to pay/release. */
export async function recoverRetentionAuthorization(pool:Pick<Pool,'query'>,intent:RetentionIntent){
 if(!intent||![intent.actorId,intent.diagnosticId].every(x=>typeof x==='string'&&uuid.test(x))||
 typeof intent.candidateHash!=='string'||!/^[0-9a-f]{64}$/.test(intent.candidateHash)||typeof intent.reason!=='string'||
 intent.reason.includes('\u0000')||[...intent.reason.replace(/^ +| +$/g,'')].length<1||[...intent.reason.replace(/^ +| +$/g,'')].length>1000)
 throw Error('invalid retention outcome identity');
 const {rows}=await pool.query<{evidence_matches:boolean;outcome:RetentionOutcome}>(`SELECT
 (c.candidate_hash=$3::text AND c.reason=btrim($4::text)
 AND d.listing_id=c.listing_id AND d.listing_version_id=c.listing_version_id
 AND x.candidate_hash=c.candidate_hash AND x.maker_id<>c.authorized_by
 AND x.candidate_hash=encode(sha256(convert_to(x.candidate::text,'UTF8')),'hex')
 AND e.evidence_hash=encode(sha256(convert_to(e.evidence::text,'UTF8')),'hex')
 AND e.evidence->>'escrowAccountId'=c.escrow_account_id::text
 AND e.evidence->>'unpaidCostCents'=c.initial_cents::text
 AND e.evidence->>'invalidEvidenceCount'='0'
 AND EXISTS(SELECT 1 FROM public.settlement_v11_candidate_reviews v WHERE v.diagnostic_id=c.diagnostic_id AND v.candidate_hash=c.candidate_hash AND v.disposition='calculation_checked' AND v.reviewer_id=c.authorized_by)
 AND (SELECT count(*) FROM public.audit_logs l WHERE l.actor_id=c.authorized_by AND l.action='settlement.retention.authorize' AND l.entity_type='listing' AND l.entity_id=c.listing_id
 AND l.details=jsonb_build_object('diagnosticId',c.diagnostic_id,'candidateHash',c.candidate_hash,'initialCents',c.initial_cents::text))=1) evidence_matches,
 jsonb_build_object('listingId',c.listing_id,'diagnosticId',c.diagnostic_id,'candidateHash',c.candidate_hash,'initialCents',c.initial_cents::text,'authorizedAt',c.created_at,'settlementApproved',false,'postingAuthorized',false) outcome
 FROM public.listing_expense_retention_commitments c
 LEFT JOIN public.settlement_diagnostic_revisions d ON d.id=c.diagnostic_id
 LEFT JOIN public.settlement_v11_allocation_candidates x ON x.diagnostic_id=c.diagnostic_id
 LEFT JOIN public.settlement_expense_liability_evidence e ON e.diagnostic_id=c.diagnostic_id
 WHERE c.diagnostic_id=$2 AND c.authorized_by=$1 AND public.treasury_staff($1)
 AND EXISTS(SELECT 1 FROM public.user_roles ur JOIN public.roles ro ON ro.id=ur.role_id AND ro.is_active
 JOIN public.role_permissions rp ON rp.role_id=ro.id JOIN public.permissions pm ON pm.id=rp.permission_id
 WHERE ur.user_id=$1 AND ur.revoked_at IS NULL AND pm.code='treasury.manage')`,
 [intent.actorId,intent.diagnosticId,intent.candidateHash,intent.reason]);
 if(!rows.length)return {state:'unresolved' as const,commandId:null,outcome:null,executionAuthorized:false as const};
 const row=rows[0],out=row?.outcome;
 if(rows.length!==1||row.evidence_matches!==true||!out||out.diagnosticId!==intent.diagnosticId||out.candidateHash!==intent.candidateHash||
 typeof out.listingId!=='string'||!uuid.test(out.listingId)||typeof out.initialCents!=='string'||!/^[1-9][0-9]{0,18}$/.test(out.initialCents)||
 BigInt(out.initialCents)>9223372036854775807n||typeof out.authorizedAt!=='string'||!Number.isFinite(Date.parse(out.authorizedAt))||
 out.settlementApproved!==false||out.postingAuthorized!==false)throw Error('retention outcome evidence conflict');
 return {state:'recorded' as const,commandId:out.diagnosticId,outcome:out,executionAuthorized:false as const};
}
