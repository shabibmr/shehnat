import {createHash} from 'node:crypto';
import type {Pool} from 'pg';
import {reconcileFinancialSnapshotOnClient,reconcileEscrowPage} from './financial-reconciliation.js';
import {readSettlementReconciliationDiagnostics} from './settlement-reconciliation-diagnostics.js';
import {reconcileFinancialSourcesOnClient} from './financial-source-reconciliation.js';
import {reconcileFinancialLifecycleOnClient} from './financial-lifecycle-reconciliation.js';
/** All diagnostic queries share one MVCC snapshot, no financial writes or release assertion. */
export async function reconcileUnified(pool:Pick<Pool,'connect'>,limit=100,maxListingPages=20){
 if(!Number.isInteger(limit)||limit<1||limit>200)throw Error('invalid limit');
 if(!Number.isInteger(maxListingPages)||maxListingPages<1||maxListingPages>100)throw Error('invalid page budget');
 const c=await pool.connect();let broken=false;
 try{
  await c.query('BEGIN ISOLATION LEVEL REPEATABLE READ READ ONLY');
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
  const settlement=await readSettlementReconciliationDiagnostics(c,limit);
  const sources=await reconcileFinancialSourcesOnClient(c,limit);
  const lifecycle=await reconcileFinancialLifecycleOnClient(c,limit);
  const truncated=ledger.journalExceptionsTruncated||ledger.negativeAccountsTruncated||ledger.nextListingId!==null||sources.truncated||lifecycle.truncated||settlement.truncated;
  const hasExceptions=ledger.journalExceptions.length>0||ledger.negativeAccounts.length>0||ledger.listings.some(r=>r.result!=='matched')||sources.exceptions.length>0||lifecycle.exceptions.length>0||settlement.exceptions.length>0;
  const report={formatVersion:2,asOf:meta.as_of,snapshotId:meta.snapshot_id,coverage:'partial',releaseCertified:false,truncated,hasExceptions,ledger,sources,lifecycle,settlement,listingPages:pages,limitations:['external_provider_finality','settlement_posting','bounded_listing_and_exception_coverage','not_a_release_certificate']};
  await c.query('COMMIT');
  return {report,sha256:createHash('sha256').update(JSON.stringify(report)).digest('hex')};
 }catch(e){try{await c.query('ROLLBACK')}catch{broken=true}throw e}finally{c.release(broken)}
}
