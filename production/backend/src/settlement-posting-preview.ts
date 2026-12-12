import {createHash} from 'node:crypto';
const max=9223372036854775807n;
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
function identity(v:string){if(typeof v!=='string'||!uuid.test(v))throw Error('invalid identity');return v}
function cents(v:string,signed=false){if(typeof v!=='string'||!(signed?/^(0|-?[1-9][0-9]{0,18})$/:/^(0|[1-9][0-9]{0,18})$/).test(v))throw Error('invalid cents');const n=BigInt(v);if(n>max||n< -max)throw Error('amount overflow');return n}
type Account={id:string;kind:'wallet'|'escrow'|'withdrawal_hold'|'compliance_hold'|'treasury'|'reserve'|'revenue'|'external';partyId:string|null;listingId?:string|null};
type Contribution={id:string;source:'investor'|'manager'|'treasury';partyId:string|null;capitalCents:string;refunded:boolean;listingVersionId:string};
type Allocation={contributionId:string;capitalCents:string;profitLossCents:string;payoutCents:string};
type Distribution={id:string;kind:'capital_and_result'|'treasury_capital_and_result'|'manager_share'|'service_fee'|'shareholder_share'|'reserve_share';contributionId:string|null;beneficiaryPartyId:string|null;destinationAccountId:string;amountCents:string};
export type PostingPreviewInput={listingId:string;listingVersionId:string;settlementVersionId:string;sourceEvidenceHash:string;managerPartyId:string;shareholderListing:boolean;escrowAccount:Account;escrowCents:string;capitalCents:string;poolCents:string;feeCents:string;managerShareCents:string;contributions:Contribution[];allocations:Allocation[];distributions:Distribution[];destinationAccounts:Account[]};
/** Structural journal plan only. No policy/approval validation, no source authenticity, no DB access.
 * Shareholder/reserve and compliance-hold distribution are intentionally unsupported.
 */
export function buildSettlementPostingPreview(input:PostingPreviewInput){
 const listingId=identity(input.listingId),listingVersionId=identity(input.listingVersionId),settlementVersionId=identity(input.settlementVersionId);
 identity(input.managerPartyId);
 if(typeof input.sourceEvidenceHash!=='string'||!/^[0-9a-f]{64}$/.test(input.sourceEvidenceHash)||input.shareholderListing!==false)throw Error('unsupported policy or evidence');
 const escrow=identity(input.escrowAccount.id);
 if(input.escrowAccount.kind!=='escrow'||input.escrowAccount.listingId!==listingId||input.escrowAccount.partyId!==null)throw Error('escrow identity mismatch');
 const balance=cents(input.escrowCents),capital=cents(input.capitalCents),pool=cents(input.poolCents,true),fee=cents(input.feeCents),manager=cents(input.managerShareCents);
 if(balance===0n)throw Error('zero escrow completion requires approved policy');
 if(capital===0n||capital+pool+fee+manager!==balance)throw Error('settlement totals mismatch');
 if([input.contributions,input.allocations,input.distributions,input.destinationAccounts].some(rows=>!Array.isArray(rows)||rows.length>10000))throw Error('invalid input size');
 const contributions=new Map<string,Contribution>();
 for(const c of input.contributions){
  const id=identity(c.id);if(contributions.has(id)||c.refunded!==false||c.listingVersionId!==listingVersionId||!['investor','manager','treasury'].includes(c.source)||cents(c.capitalCents)===0n)throw Error('invalid contribution');
  if(c.source==='treasury'?c.partyId!==null:typeof c.partyId!=='string'||!uuid.test(c.partyId))throw Error('invalid contribution beneficiary');
  if(c.source==='manager'&&c.partyId!==input.managerPartyId)throw Error('manager contribution mismatch');
  contributions.set(id,c);
 }
 const allocations=new Map<string,bigint>();let capitalTotal=0n,poolTotal=0n;
 for(const a of input.allocations){
  const c=contributions.get(a.contributionId);if(!c||allocations.has(a.contributionId)||a.capitalCents!==c.capitalCents)throw Error('allocation identity mismatch');
  const principal=cents(a.capitalCents),result=cents(a.profitLossCents,true),payout=cents(a.payoutCents);
  if(principal+result!==payout)throw Error('allocation payout mismatch');
  allocations.set(a.contributionId,payout);capitalTotal+=principal;poolTotal+=result;
 }
 if(allocations.size!==contributions.size||capitalTotal!==capital||poolTotal!==pool)throw Error('allocation totals mismatch');
 const accounts=new Map<string,Account>();
 for(const a of input.destinationAccounts){const id=identity(a.id);if(accounts.has(id)||id===escrow)throw Error('duplicate destination');accounts.set(id,a)}
 // One wallet per party and one platform account per kind are schema invariants.
 const destinationIdentity=new Set<string>();
 for(const a of accounts.values()){
  if(a.listingId!=null||!['wallet','treasury','revenue'].includes(a.kind)||(a.kind==='wallet'?(typeof a.partyId!=='string'||!uuid.test(a.partyId)):a.partyId!==null))throw Error('unsupported destination identity');
  const key=a.kind+':'+(a.partyId??'platform');if(destinationIdentity.has(key))throw Error('ambiguous destination account');destinationIdentity.add(key);
 }
 const seen=new Set<string>(),distributed=new Set<string>(),credits=new Map<string,bigint>();let feeTotal=0n,managerTotal=0n;
 for(const d of input.distributions){
  const id=identity(d.id),dest=accounts.get(d.destinationAccountId),amount=cents(d.amountCents);
  if(seen.has(id)||!dest||amount===0n)throw Error('invalid distribution');
  seen.add(id);
  if(d.kind==='capital_and_result'||d.kind==='treasury_capital_and_result'){
   const cid=d.contributionId;if(cid===null||distributed.has(cid)||allocations.get(cid)!==amount)throw Error('allocation distribution mismatch');
   const c=contributions.get(cid);if(!c)throw Error('missing contribution');
   if(c.source==='treasury'){
    if(d.kind!=='treasury_capital_and_result'||dest.kind!=='treasury'||dest.partyId!==null||d.beneficiaryPartyId!==null)throw Error('treasury destination mismatch');
   }else if(d.kind!=='capital_and_result'||dest.kind!=='wallet'||dest.partyId!==c.partyId||d.beneficiaryPartyId!==c.partyId)throw Error('participant destination mismatch');
   distributed.add(cid);
  }else{
   if(d.contributionId!==null)throw Error('unexpected allocation');
   if(d.kind==='service_fee'){if(dest.kind!=='revenue'||dest.partyId!==null||d.beneficiaryPartyId!==null)throw Error('fee destination mismatch');feeTotal+=amount}
   else if(d.kind==='manager_share'){if(dest.kind!=='wallet'||dest.partyId!==input.managerPartyId||d.beneficiaryPartyId!==input.managerPartyId)throw Error('manager destination mismatch');managerTotal+=amount}
   else throw Error('unsupported distribution policy');
  }
  credits.set(dest.id,(credits.get(dest.id)??0n)+amount);
 }
 if([...allocations].some(([cid,payout])=>payout>0n&&!distributed.has(cid))||feeTotal!==fee||managerTotal!==manager||[...credits.values()].reduce((a,b)=>a+b,0n)!==balance)throw Error('distribution totals mismatch');
 const lines=[{account_id:escrow,amount_cents:(-balance).toString()},...[...credits].map(([account_id,n])=>({account_id,amount_cents:n.toString()}))].sort((a,b)=>a.account_id<b.account_id?-1:a.account_id>b.account_id?1:0);
 if(lines.length<2||lines.length>10000)throw Error('journal line capacity exceeded');
 // Bind the individual source/allocation/distribution identities as well as net journal lines.
 // Reordering rows cannot change the evidence digest; reassignment of equal-value distributions can.
 const compare=(a:string,b:string)=>a<b?-1:a>b?1:0;
 const evidence={managerPartyId:input.managerPartyId,shareholderListing:false,escrowCents:balance.toString(),capitalCents:capital.toString(),poolCents:pool.toString(),feeCents:fee.toString(),managerShareCents:manager.toString(),
 escrowAccount:{id:escrow,kind:'escrow',partyId:null,listingId},
 contributions:input.contributions.map(c=>({id:c.id,source:c.source,partyId:c.partyId,capitalCents:c.capitalCents,refunded:false,listingVersionId:c.listingVersionId})).sort((a,b)=>compare(a.id,b.id)),
 allocations:input.allocations.map(a=>({contributionId:a.contributionId,capitalCents:a.capitalCents,profitLossCents:a.profitLossCents,payoutCents:a.payoutCents})).sort((a,b)=>compare(a.contributionId,b.contributionId)),
 distributions:input.distributions.map(d=>({id:d.id,kind:d.kind,contributionId:d.contributionId,beneficiaryPartyId:d.beneficiaryPartyId,destinationAccountId:d.destinationAccountId,amountCents:d.amountCents})).sort((a,b)=>compare(a.id,b.id)),
 destinations:input.destinationAccounts.map(a=>({id:a.id,kind:a.kind,partyId:a.partyId,listingId:a.listingId??null})).sort((a,b)=>compare(a.id,b.id))};
 const allocationEvidenceHash=createHash('sha256').update(JSON.stringify(evidence)).digest('hex');
 const preview={formatVersion:2,listingId,listingVersionId,settlementVersionId,sourceEvidenceHash:input.sourceEvidenceHash,allocationEvidenceHash,lines,policyApproved:false,executionEnabled:false,sourceAttested:false};
 return {...preview,previewHash:createHash('sha256').update(JSON.stringify(preview)).digest('hex')};
}

/** Recompute both evidence and journal hash before operator review. This cannot authorize posting. */
export function verifySettlementPostingPreview(input:PostingPreviewInput,expectedHash:string){
 const preview=buildSettlementPostingPreview(input);
 if(typeof expectedHash!=='string'||preview.previewHash!==expectedHash)throw Error('posting preview evidence changed');
 return preview;
}

/** Compare a structurally validated preview to observed journal evidence. Neither is trusted
 * source attestation. This diagnostic must not be used to post or approve a settlement.
 */
export function reconcileSettlementPostingPreview(input:PostingPreviewInput,expectedHash:string,observed:{transactionId:string;kind:string;reference:string|null;status:string;reversesTransactionId:string|null;lines:{account_id:string;amount_cents:string}[]}){
 const preview=verifySettlementPostingPreview(input,expectedHash);
 identity(observed.transactionId);
 if(!Array.isArray(observed.lines)||observed.lines.length>10000)throw Error('invalid observed journal');
 const reasons:string[]=[];
 // The posting command and final kind/reference policy are not approved. Require an explicit
 // proposed kind/reference for diagnostics; no inference that such a journal is authorized.
 if(observed.kind!=='settlement_posting'||observed.reference!==preview.settlementVersionId)reasons.push('proposed_journal_identity_mismatch');
 if(observed.status!=='posted'||observed.reversesTransactionId!==null)reasons.push('journal_state_mismatch');
 const actual=new Map<string,bigint>();let total=0n;
 for(const line of observed.lines){
  const account=identity(line.account_id),amount=cents(line.amount_cents,true);
  if(amount===0n||actual.has(account))throw Error('invalid observed journal line');
  actual.set(account,amount);total+=amount;
 }
 if(total!==0n)reasons.push('journal_unbalanced');
 const expected=new Map(preview.lines.map(l=>[l.account_id,BigInt(l.amount_cents)]));
 const differences=[...new Set([...expected.keys(),...actual.keys()])].sort().flatMap(accountId=>{
  const a=actual.get(accountId)??0n,e=expected.get(accountId)??0n;
  return a===e?[]:[{accountId,expectedCents:e.toString(),observedCents:a.toString(),differenceCents:(a-e).toString()}];
 });
 if(differences.length)reasons.push('journal_line_mismatch');
 return {previewHash:preview.previewHash,transactionId:observed.transactionId,structurallyMatched:reasons.length===0,reasons,differences,policyApproved:false,sourceAttested:false,executionEnabled:false};
}
