import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const cents=/^(0|[1-9][0-9]{0,18})$/;
type Line={kind:'participant_payout'|'manager_share'|'treasury_payout'|'shareholder_share'|'reserve'|'platform_fee';partyId:string|null;contributionId:string|null;amountCents:string;accountId:string;accountCode:string;partyStatus:string|null};
type CandidateRow={candidate_hash:string;candidate:Record<string,any>;manager_party_id:string|null};
type AccountRow={id:string;code:string;kind:string;party_id:string|null;listing_id:string|null;currency_code:string;party_status:string|null};
const platform={treasury:'platform:treasury',reserve:'platform:reserve',revenue:'platform:revenue'} as const;
function amount(value:unknown,label:string){
 if(typeof value!=='string'||!cents.test(value))throw Error('destination conflict: '+label);
 return BigInt(value);
}
/** Operator connection only. Read-only: no locks, writes, posting or execution authority.
 * Turns an immutable shareholder v1.1 candidate into typed distribution lines and proves every
 * destination account exists, is in USD and belongs to the stated owner. Calculation is
 * not re-derived here; the candidate hash is the source. A party's current status is reported,
 * never used to refuse a credit, so a suspended participant keeps a wallet destination. */
export async function verifyShareholderDistributionDestinations(pool:Pick<Pool,'query'>,diagnosticId:string){
 if(typeof diagnosticId!=='string'||!uuid.test(diagnosticId))throw Error('invalid diagnostic');
 const {rows:found}=await pool.query<CandidateRow>(`SELECT x.candidate_hash,x.candidate,
 p.evidence#>>'{snapshot,listing,manager_party_id}' manager_party_id
 FROM public.settlement_v11_allocation_candidates x
 JOIN public.settlement_preparation_evidence p ON p.diagnostic_id=x.diagnostic_id AND p.evidence_hash=x.preparation_hash
 WHERE x.diagnostic_id=$1::uuid`,[diagnosticId]);
 if(found.length!==1)return {state:'unresolved' as const,distribution:null,executionAuthorized:false as const};
 const {candidate_hash:candidateHash,candidate,manager_party_id:managerPartyId}=found[0];
 const calc=candidate?.calculation;
 if(!calc||calc.state!=='calculated'||calc.zeroDistribution!==false||candidate.executionEnabled!==false||candidate.eligibleForApproval!==false
 ||!Number.isInteger(candidate.shareholderShareBps)||!Array.isArray(calc.allocations)||!Array.isArray(calc.shareholderBeneficiaries)
 ||!managerPartyId||!uuid.test(managerPartyId))throw Error('destination conflict: candidate');
 const allowed=new Set([candidate.buyerPartyId,candidate.managerShareholderPartyId].filter((x:unknown)=>typeof x==='string'));
 const pending:Omit<Line,'accountId'|'accountCode'|'partyStatus'>[]=[];
 for(const a of calc.allocations){
  if(!uuid.test(a?.id)||!['investor','manager','treasury'].includes(a?.source))throw Error('destination conflict: allocation');
  const payout=amount(a.payout,'allocation payout');
  if(a.source==='treasury'||payout===0n)continue; // Treasury is paid as one line below; zero lines are not rows.
  if(!uuid.test(a.partyId))throw Error('destination conflict: allocation party');
  pending.push({kind:'participant_payout',partyId:a.partyId,contributionId:a.id,amountCents:payout.toString()});
 }
 const manager=amount(calc.manager,'manager'),treasury=amount(calc.treasuryPayout,'treasury payout'),shareholder=amount(calc.shareholder,'shareholder'),
  reserve=amount(calc.reserve,'reserve'),fee=amount(calc.fee,'fee'),distributable=amount(calc.distributable,'distributable');
 if(manager>0n)pending.push({kind:'manager_share',partyId:managerPartyId,contributionId:null,amountCents:manager.toString()});
 if(treasury>0n)pending.push({kind:'treasury_payout',partyId:null,contributionId:null,amountCents:treasury.toString()});
 let beneficiaryTotal=0n;const seen=new Set<string>();
 for(const b of calc.shareholderBeneficiaries){
  const value=amount(b?.amount,'beneficiary');
  if(value===0n||!uuid.test(b.partyId)||!allowed.has(b.partyId)||seen.has(b.partyId))throw Error('destination conflict: beneficiary');
  seen.add(b.partyId);beneficiaryTotal+=value;
  pending.push({kind:'shareholder_share',partyId:b.partyId,contributionId:null,amountCents:value.toString()});
 }
 if(beneficiaryTotal!==shareholder)throw Error('destination conflict: beneficiary total');
 if(reserve>0n)pending.push({kind:'reserve',partyId:null,contributionId:null,amountCents:reserve.toString()});
 if(fee>0n)pending.push({kind:'platform_fee',partyId:null,contributionId:null,amountCents:fee.toString()});
 const total=pending.reduce((n,x)=>n+BigInt(x.amountCents),0n);
 if(total!==distributable||pending.length===0)throw Error('destination conflict: conservation');
 const partyIds=[...new Set(pending.map(x=>x.partyId).filter((x):x is string=>x!==null))];
 const {rows:accounts}=await pool.query<AccountRow>(`SELECT a.id,a.code,a.kind,a.party_id,a.listing_id,a.currency_code,p.status party_status
 FROM public.ledger_accounts a LEFT JOIN public.parties p ON p.id=a.party_id
 WHERE (a.kind='wallet' AND a.party_id=ANY($1::uuid[])) OR (a.kind IN('treasury','reserve','revenue') AND a.party_id IS NULL AND a.listing_id IS NULL)`,[partyIds]);
 const wallet=new Map<string,AccountRow>(),singleton=new Map<string,AccountRow>();
 for(const a of accounts){
  if(a.currency_code!=='USD')throw Error('destination conflict: currency');
  if(a.kind==='wallet'){if(!a.party_id||wallet.has(a.party_id))throw Error('destination conflict: wallet');wallet.set(a.party_id,a);}
  else{if(singleton.has(a.kind))throw Error('destination conflict: platform account');singleton.set(a.kind,a);}
 }
 const platformKind:Record<string,keyof typeof platform>={treasury_payout:'treasury',reserve:'reserve',platform_fee:'revenue'};
 const lines:Line[]=pending.map(x=>{
  if(x.partyId){
   const a=wallet.get(x.partyId);
   if(!a||a.party_id!==x.partyId||a.listing_id!==null||a.code.length===0)throw Error('destination conflict: wallet missing');
   return {...x,accountId:a.id,accountCode:a.code,partyStatus:a.party_status};
  }
  const kind=platformKind[x.kind],a=kind?singleton.get(kind):undefined;
  if(!kind||!a||a.code!==platform[kind])throw Error('destination conflict: platform account');
  return {...x,accountId:a.id,accountCode:a.code,partyStatus:null};
 });
 // Every line needs its own destination identity; one account may legitimately receive several lines
 // only when the same party appears twice (e.g. manager capital and manager share).
 const distribution={diagnosticId,candidateHash,totalCents:total.toString(),lines};
 const destinationDigest=createHash('sha256').update(JSON.stringify(distribution)).digest('hex');
 return {state:'verified' as const,distribution:{...distribution,destinationDigest},executionAuthorized:false as const};
}
