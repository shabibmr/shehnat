import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
import {reconcileFinancialSnapshotOnClient,reconcileEscrowPage,reconcileJournalPage,reconcileNegativeAccountPage} from './financial-reconciliation.js';
import {readSettlementReconciliationDiagnostics} from './settlement-reconciliation-diagnostics.js';
import {reconcileFinancialSourcesOnClient} from './financial-source-reconciliation.js';
import {reconcileFinancialLifecycleOnClient} from './financial-lifecycle-reconciliation.js';
type Page<T>={exceptions:T[];truncated:boolean};
async function continuePages<T>(initial:Page<T>,maxPages:number,key:(row:T)=>string,fetch:(last:T)=>Promise<Page<T>>){
 const result={exceptions:[...initial.exceptions],truncated:initial.truncated,pages:1};
 while(result.truncated&&result.pages<maxPages){
  const last=result.exceptions.at(-1);if(!last)throw Error('missing exception cursor');
  const page=await fetch(last);let prior=key(last);
  if(!page.exceptions.length)throw Error('empty continuation');
  for(const row of page.exceptions){const next=key(row);if(next<=prior)throw Error('invalid exception continuation');prior=next}
  result.exceptions.push(...page.exceptions);result.truncated=page.truncated;result.pages++;
 }
 return result;
}
/** All diagnostic queries share one MVCC snapshot, no financial writes or release assertion. */
export async function reconcileUnified(pool:Pick<Pool,'connect'>,limit=100,maxListingPages=20,maxExceptionPages=20){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 if(!Number.isInteger(maxListingPages)||maxListingPages<1||maxListingPages>100)throw Error('invalid page budget');
 if(!Number.isInteger(maxExceptionPages)||maxExceptionPages<1||maxExceptionPages>100)throw Error('invalid exception page budget');
 const c=await pool.connect();let broken=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
  await c.query("SET LOCAL statement_timeout = '15s'");
  await c.query("SET LOCAL idle_in_transaction_session_timeout = '30s'");
  const {rows:[meta]}=await c.query<{as_of:string;snapshot_id:string}>("SELECT transaction_timestamp()::text as_of,pg_current_snapshot()::text snapshot_id");
  if(!meta)throw Error('missing snapshot metadata');
  const ledger=await reconcileFinancialSnapshotOnClient(c,null,limit);
  let pages=1;
  while(ledger.nextListingId!==null&&pages<maxListingPages){
   const cursor=ledger.nextListingId;
   const page=await reconcileEscrowPage(c,cursor,limit);
   if(!page.listings.length||page.listings.some(r=>r.listing_id<=cursor)||(page.nextListingId!==null&&page.nextListingId<=cursor))throw Error('invalid listing continuation');
   ledger.listings.push(...page.listings);ledger.nextListingId=page.nextListingId;pages++;
  }
  const journals=await continuePages({exceptions:ledger.journalExceptions,truncated:ledger.journalExceptionsTruncated},maxExceptionPages,r=>r.transaction_id,last=>reconcileJournalPage(c,last.transaction_id,200));
  const negative=await continuePages({exceptions:ledger.negativeAccounts,truncated:ledger.negativeAccountsTruncated},maxExceptionPages,r=>r.account_id,last=>reconcileNegativeAccountPage(c,last.account_id,200));
  ledger.journalExceptions=journals.exceptions;ledger.journalExceptionsTruncated=journals.truncated;
  ledger.negativeAccounts=negative.exceptions;ledger.negativeAccountsTruncated=negative.truncated;
  const settlementInitial=await readSettlementReconciliationDiagnostics(c,limit);
  const settlement={...settlementInitial,...await continuePages(settlementInitial,maxExceptionPages,r=>[r.settlement_id,r.settlement_version_id??'00000000-0000-0000-0000-000000000000',r.reason].join('|'),last=>readSettlementReconciliationDiagnostics(c,limit,last))};
  const exceptionKey=(r:{domain:string;entity_id:string;reason:string})=>[r.domain,r.entity_id,r.reason].join('|');
  const sourceInitial=await reconcileFinancialSourcesOnClient(c,limit);
  const sources={...sourceInitial,...await continuePages(sourceInitial,maxExceptionPages,exceptionKey,last=>reconcileFinancialSourcesOnClient(c,limit,last))};
  const lifecycleInitial=await reconcileFinancialLifecycleOnClient(c,limit);
  const lifecycle={...lifecycleInitial,...await continuePages(lifecycleInitial,maxExceptionPages,exceptionKey,last=>reconcileFinancialLifecycleOnClient(c,limit,last))};
  const truncated=ledger.journalExceptionsTruncated||ledger.negativeAccountsTruncated||ledger.nextListingId!==null||sources.truncated||lifecycle.truncated||settlement.truncated;
  const hasExceptions=ledger.journalExceptions.length>0||ledger.negativeAccounts.length>0||ledger.listings.some(r=>r.result!=='matched')||sources.exceptions.length>0||lifecycle.exceptions.length>0||settlement.exceptions.length>0;
  const report={formatVersion:3,asOf:meta.as_of,snapshotId:meta.snapshot_id,coverage:'partial',releaseCertified:false,truncated,hasExceptions,ledger,sources,lifecycle,settlement,listingPages:pages,exceptionPages:{journals:journals.pages,negativeAccounts:negative.pages,sources:sources.pages,lifecycle:lifecycle.pages,settlement:settlement.pages},limitations:['external_provider_finality','settlement_posting','bounded_listing_and_exception_coverage','not_a_release_certificate']};
  await c.query('COMMIT');
  return {report,sha256:createHash('sha256').update(JSON.stringify(report)).digest('hex')};
 }catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
