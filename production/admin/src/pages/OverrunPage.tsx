import {useState,useRef} from 'react';
import {OperationsOverview} from '../components/OperationsOverview';
import {ExecutedExpenseEvidence} from '../components/IndependentExpenseApproval';
import {captureApiSession} from '../api/client';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {useMe} from '../auth/auth';
import {overrun,uuid,allowedActions,type OverrunItem,type OverrunAction,type OverrunQuote,type Proposal} from '../api/overrun';
import {Card,Page,Loading,ErrorNote,Status} from '../components/ui';
import {usd} from '../lib/format';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {verifyAndRunOverrun} from '../lib/overrunOutcomeEvidence';
import {ExportButtons} from '../components/ExportButtons';
import {overrunReport} from '../lib/reports';

export function QuoteAmounts({quote}:{quote:OverrunQuote}){
 return <dl className="details">{[['Expense',quote.amountCents],['Budget excess',quote.budgetExcessCents],['Reserved proceeds',quote.proceedsCents],['Available capital',quote.availableCapitalCents],['Treasury shortfall',quote.shortfallCents]].map(([label,value])=><div className="details-row" key={label}><dt>{label}</dt><dd>{usd(value)}</dd></div>)}</dl>
}
type Intent={key:string;expense:string;payload:Proposal};
const isRecord=(v:unknown):v is Record<string,unknown>=>v!==null&&typeof v==='object'&&!Array.isArray(v);
const validKey=(v:unknown):v is string=>typeof v==='string'&&/^[A-Za-z0-9_.:-]{1,100}$/.test(v);
const validVersion=(v:unknown):v is number=>typeof v==='number'&&Number.isSafeInteger(v)&&v>=1&&v<=2147483647;
const validReason=(v:unknown):v is string=>typeof v==='string'&&v.trim().length>0&&v.length<=1000;
export function decodeProposalIntent(v:unknown,expense:string):Intent{
 if(!isRecord(v)||!validKey(v.key)||v.expense!==expense||!isRecord(v.payload))throw Error('Invalid saved overrun proposal');
 const p=v.payload;
 if(typeof p.quoteDigest!=='string'||!/^[0-9a-f]{64}$/.test(p.quoteDigest)||!validVersion(p.expenseVersion)||!validReason(p.reason)||typeof p.documentVersionId!=='string'||!uuid(p.documentVersionId))throw Error('Invalid saved overrun proposal');
 return {key:v.key,expense,payload:{quoteDigest:p.quoteDigest,expenseVersion:p.expenseVersion,reason:p.reason,documentVersionId:p.documentVersionId}};
}
type DecisionIntent={key:string;version:number;action:OverrunAction;reason:string};
export function decodeDecisionIntent(v:unknown):DecisionIntent{
 if(!isRecord(v)||!validKey(v.key)||!validVersion(v.version)||!validReason(v.reason)||!(v.action==='approve'||v.action==='reject'||v.action==='cancel'||v.action==='execute'))throw Error('Invalid saved overrun decision');
 return {key:v.key,version:v.version,action:v.action,reason:v.reason};
}
function readIntent<T>(owner:string,key:string,decode:(v:unknown)=>T):{value:T|null;invalid:boolean}{
 if(!isDraftOwner(sessionStorage,owner))return {value:null,invalid:true};
 try{const saved=sessionStorage.getItem(key);return {value:saved===null?null:decode(JSON.parse(saved)),invalid:false};}
 catch{return {value:null,invalid:true};}
}
function ProposalForm({shipment,quote,owner,onDone}:{shipment:string;quote:OverrunQuote;owner:string;onDone:()=>void}){
 const key=draftKey(owner,'overrun-intent:'+quote.expenseId);
 const [restored]=useState(()=>readIntent(owner,key,v=>decodeProposalIntent(v,quote.expenseId)));
 const [intent,setIntent]=useState<Intent|null>(restored.value);
 const [reason,setReason]=useState(intent?.payload.reason??'');
 const [doc,setDoc]=useState(intent?.payload.documentVersionId??'');
 const [file,setFile]=useState<File|null>(null);
 const [error,setError]=useState<unknown>(null);
 const [busy,setBusy]=useState(false);const lock=useRef(false);
 const [confirmed,setConfirmed]=useState(false);
 async function run(fn:()=>Promise<void>){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await fn()}catch(e){setError(e)}finally{lock.current=false;setBusy(false)}}
 async function upload(){if(!file||file.size<1||file.size>5242880||!['application/pdf','image/jpeg','image/png'].includes(file.type))throw new Error('Select a PDF, JPEG or PNG of at most 5 MB');
 const ensureSession=captureApiSession();const bytes=new Uint8Array(await file.arrayBuffer());ensureSession();let binary='';for(let i=0;i<bytes.length;i+=8192)binary+=String.fromCharCode(...bytes.subarray(i,i+8192));
 ensureSession();const result=await overrun.upload(shipment,{filename:file.name,mimeType:file.type,base64:btoa(binary)});if(result.scanStatus!=='clean'||!uuid(result.documentVersionId))throw new Error('Evidence not verified');setDoc(result.documentVersionId);setConfirmed(false)}
 async function submit(){if(restored.invalid||!isDraftOwner(sessionStorage,owner))throw new Error('Resolve saved command recovery before submitting');const pending=intent??{key:crypto.randomUUID(),expense:quote.expenseId,payload:{quoteDigest:quote.quoteDigest??'',expenseVersion:quote.expenseVersion,reason:reason.trim(),documentVersionId:doc}};
 sessionStorage.setItem(key,JSON.stringify(pending));setIntent(pending);const ensureSession=captureApiSession();const outcome=await verifyAndRunOverrun(pending.key,'proposal',pending.expense,pending.payload,ensureSession);ensureSession();
 if(!isDraftOwner(sessionStorage,owner)||sessionStorage.getItem(key)!==JSON.stringify(pending))throw Error('Saved command or staff session changed');sessionStorage.removeItem(key);setIntent(null);setReason('');setDoc('');setConfirmed(false);onDone();if(outcome.status==='abandoned')throw Error('Original proposal was abandoned; no execution recorded')}
 return <Card title="Operations request"><QuoteAmounts quote={quote}/><p>{quote.executionEnabled?'Release gates enabled':'Financial approval and execution disabled'}. Proposal does not transfer funds.</p>
 {restored.invalid&&<p role="alert">Saved proposal cannot be verified. Resolve the original command in recovery before creating another submission.</p>}
 {intent&&<p role="status">Unresolved submission. Retry the exact original request; do not create another request until resolved. Original expense version: {intent.payload.expenseVersion}.</p>}
 <label className="field">Supporting evidence (PDF/JPEG/PNG)<input type="file" accept="application/pdf,image/jpeg,image/png" disabled={busy||!!intent||restored.invalid} onChange={e=>setFile(e.target.files?.[0]??null)}/></label>
 <button className="btn btn-secondary" disabled={busy||!!intent||restored.invalid||!file} onClick={()=>void run(upload)}>Upload and scan</button>
 <label className="field">Clean evidence version ID<input value={doc} readOnly={!!intent} disabled={busy} onChange={e=>{setDoc(e.target.value);setConfirmed(false)}}/></label>
 <label className="field">Reason<textarea maxLength={1000} disabled={busy||!!intent} value={reason} onChange={e=>{setReason(e.target.value);setConfirmed(false)}}/></label>
 <label><input type="checkbox" checked={confirmed} onChange={e=>setConfirmed(e.target.checked)}/> Confirm the exact server quote and evidence</label>
 {error!=null&&<ErrorNote error={error}/>}
 <button className="btn btn-primary" disabled={busy||restored.invalid||!confirmed||(!intent&&(!quote.quoteDigest||!uuid(doc)||!reason.trim()||!([quote.shortfallCents,quote.budgetExcessCents].some(v=>/^[1-9][0-9]*$/.test(v)))))} onClick={()=>void run(submit)}>{intent?'Retry original proposal':'Submit overrun request'}</button></Card>
}
function Review({item,gate,finance,shipment,owner,onDone}:{item:OverrunItem;gate:boolean;finance:boolean;shipment:string;owner:string;onDone:()=>void}){
 const storageKey=draftKey(owner,'overrun-decision:'+item.id);
 const [restored]=useState(()=>readIntent(owner,storageKey,decodeDecisionIntent));
 const [pending,setPending]=useState<DecisionIntent|null>(restored.value);
 const [action,setAction]=useState<OverrunAction|''>(pending?.action??'');const [reason,setReason]=useState(pending?.reason??'');const [error,setError]=useState<unknown>(null);const [busy,setBusy]=useState(false);const lock=useRef(false);
 const actions=allowedActions(item.status,gate,finance);
 async function run(fn:()=>Promise<void>){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await fn()}catch(e){setError(e);onDone()}finally{lock.current=false;setBusy(false)}}
 return <Card title={'Request '+item.id}><Status value={item.status}/><p>Expense {item.expense_id} · version {item.version}</p><p>Expense {usd(item.amount_cents)} · Budget excess {usd(item.budget_excess_cents)} · Reserved proceeds {usd(item.proceeds_cents)} · Treasury shortfall {usd(item.shortfall_cents)}</p><p>{item.reason}</p><p>{item.decision_reason}</p><p>Evidence: {item.evidence_version_id}</p>
 <button className="btn btn-secondary" disabled={busy||!uuid(shipment)} onClick={()=>void run(async()=>{const blob=await overrun.evidence(shipment,item.evidence_version_id);const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download='overrun-evidence';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)})}>Download request evidence</button>
 {item.journal_id&&<p>Journal: {item.journal_id} · Contribution: {item.contribution_id}</p>}
 {restored.invalid&&<p role="alert">Saved decision cannot be verified. Resolve the original command in recovery before submitting another decision.</p>}
 {(actions.length>0||(pending&&finance))&&<><p>Independent Finance or Owner only. The server rejects self-approval and stale snapshots.</p><label className="field">Decision<select value={action} disabled={busy||!!pending} onChange={e=>setAction(e.target.value as OverrunAction)}><option value="">Select</option>{(pending?[pending.action]:actions).map(a=><option key={a}>{a}</option>)}</select></label><label className="field">Decision reason<textarea maxLength={1000} value={reason} disabled={busy||!!pending} onChange={e=>setReason(e.target.value)}/></label><button className="btn btn-primary" disabled={busy||restored.invalid||!action||(!pending&&!actions.includes(action))||!reason.trim()} onClick={()=>void run(async()=>{if(restored.invalid||!action||!isDraftOwner(sessionStorage,owner))return;const original=pending??{key:crypto.randomUUID(),version:item.version,action,reason:reason.trim()};sessionStorage.setItem(storageKey,JSON.stringify(original));setPending(original);const ensureSession=captureApiSession();const outcome=await verifyAndRunOverrun(original.key,'decision',item.id,{version:original.version,action:original.action,reason:original.reason},ensureSession);ensureSession();if(!isDraftOwner(sessionStorage,owner)||sessionStorage.getItem(storageKey)!==JSON.stringify(original))throw Error('Saved command or staff session changed');sessionStorage.removeItem(storageKey);setPending(null);setAction('');setReason('');onDone();if(outcome.status==='abandoned')throw Error('Original decision was abandoned; no execution recorded')})}>{pending?'Retry original decision':('Confirm '+(action||'decision'))}</button></>}
 {error!=null&&<ErrorNote error={error}/>}</Card>
}
export function OverrunPage(){
 const me=useMe(),client=useQueryClient();const cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});const authorized=!cap.error&&(cap.data?.operations===true||cap.data?.finance===true);const finance=authorized&&cap.data?.finance===true;
 const [discoveryOffset,setDiscoveryOffset]=useState(0);const discovery=useQuery({queryKey:['overrun-discovery',discoveryOffset],queryFn:()=>overrun.discovery(discoveryOffset),enabled:authorized});
 const [listingInput,setListingInput]=useState(''),[shipmentInput,setShipmentInput]=useState(''),[listing,setListing]=useState(''),[shipment,setShipment]=useState(''),[expense,setExpense]=useState(''),[offset,setOffset]=useState(0);
 const expenses=useQuery({queryKey:['overrun-expenses',shipment],queryFn:()=>overrun.expenses(shipment),enabled:authorized&&uuid(shipment)});
 const quote=useQuery({queryKey:['overrun-quote',expense],queryFn:()=>overrun.quote(expense),enabled:authorized&&uuid(expense)});
 const summary=useQuery({queryKey:['overrun-summary',listing,offset],queryFn:()=>overrun.summary(listing,offset),enabled:authorized&&uuid(listing)});
 const refresh=()=>{void client.invalidateQueries({queryKey:['overrun-commands']});void client.invalidateQueries({queryKey:['overrun-summary']});void client.invalidateQueries({queryKey:['overrun-quote']});void client.invalidateQueries({queryKey:['overrun-expenses']});void client.invalidateQueries({queryKey:['shipment-expenses']});void client.invalidateQueries({queryKey:['treasury-overview']});void client.invalidateQueries({queryKey:['financial-overview']})};
 if(cap.isPending)return <Page title="Overrun funding"><Loading/></Page>;
 if(!authorized)return <Page title="Overrun funding"><p role="alert">Overrun access unavailable.</p>{cap.error&&<ErrorNote error={cap.error}/>}</Page>;
 return <Page title="Overrun funding">{cap.data?.operations===true&&<OperationsOverview/>}<RecoveryPanel onDone={refresh}/><Card title="Find listing and shipment"><p>Select an approved listing and shipment. Access is verified by the server.</p>{discovery.error&&<ErrorNote error={discovery.error}/>}<label className="field">Available shipments<select value={shipmentInput} onChange={e=>{const row=discovery.data?.items.find(x=>x.shipment_id===e.target.value);setShipmentInput(row?.shipment_id??'');setListingInput(row?.listing_id??'')}}><option value="">Select shipment</option>{discovery.data?.items.map(x=><option key={x.shipment_id} value={x.shipment_id}>{x.listing_number} · {x.listing_name} · {x.shipment_name}</option>)}</select></label><button disabled={discoveryOffset===0||discovery.isFetching} onClick={()=>setDiscoveryOffset(Math.max(0,discoveryOffset-100))}>Previous shipments</button><button disabled={!discovery.data?.hasMore||discovery.isFetching||discoveryOffset>=100000} onClick={()=>setDiscoveryOffset(discoveryOffset+100)}>Next shipments</button><label className="field">Listing ID<input value={listingInput} onChange={e=>setListingInput(e.target.value.trim())}/></label><label className="field">Shipment ID<input value={shipmentInput} onChange={e=>setShipmentInput(e.target.value.trim())}/></label><button className="btn btn-primary" disabled={!uuid(listingInput)||!uuid(shipmentInput)} onClick={()=>{setListing(listingInput);setShipment(shipmentInput);setExpense('');setOffset(0)}}>Load records</button></Card>
 {expenses.isFetching&&uuid(shipment)&&<Loading/>}{expenses.error&&<ErrorNote error={expenses.error}/>}
 {expenses.data&&<Card title="Shipment expenses"><label className="field">Expense<select value={expense} onChange={e=>setExpense(e.target.value)}><option value="">Select expense</option>{expenses.data.items.map(e=><option key={e.id} value={e.id}>{e.description} · {e.status} · {usd(e.actual_amount_cents)}</option>)}</select></label>{expenses.data.hasMore&&<p>Only the first 100 expenses are available from this endpoint.</p>}</Card>}
 {quote.error&&<ErrorNote error={quote.error}/>}
 {quote.data&&!quote.error&&!quote.isFetching&&quote.data.listingId===listing&&quote.data.shipmentId===shipment&&quote.data.canPropose===true&&cap.data?.operations===true&&<ProposalForm key={shipment+":"+expense+":"+quote.data.expenseVersion+":"+quote.data.shortfallCents+":"+quote.data.budgetExcessCents+":"+quote.data.proceedsCents+":"+quote.data.availableCapitalCents} shipment={shipment} quote={quote.data} owner={me.id} onDone={refresh}/>}
 {quote.data&&quote.data.listingId!==listing&&<p role="alert">Selected expense does not belong to this listing.</p>}
 {summary.error&&<ErrorNote error={summary.error}/>}
 {summary.data&&<><Card title="Listing capital and reconciliation"><ExportButtons report="overrun-funding" name="Overrun funding" entityId={listing} build={() => {const row=discovery.data?.items.find(x=>x.shipment_id===shipment);return overrunReport(listing,shipment,row?`${row.listing_number} · ${row.listing_name} · ${row.shipment_name}`:`Listing ${listing} · Shipment ${shipment}`);}} /><p>Original target {usd(summary.data.originalTargetCents)}</p><p>Initial capital {usd(summary.data.initialCapitalCents)}</p><p>Overrun capital {usd(summary.data.overrunCapitalCents)}</p><p>Total net capital {usd(summary.data.totalNetCapitalCents)}</p><p>Expected escrow {usd(summary.data.expectedEscrowCents)} · Actual escrow {usd(summary.data.actualEscrowCents)}</p><Status value={summary.data.reconciliationStatus}/><p>{summary.data.executionEnabled?'Release gates enabled':'Financial approval and execution disabled'}</p></Card>
 {finance&&!expenses.error&&!summary.error&&expenses.data?.items.filter(e=>e.id===expense).map(e=><ExecutedExpenseEvidence key={me.id+':'+listing+':'+shipment+':'+e.id+':'+e.version} listingId={listing} shipmentId={shipment} expense={e} summary={summary.data!}/>)}
 {summary.data.items.map(item=><Review key={item.id} item={item} gate={summary.data.executionEnabled&&!summary.isFetching} finance={finance&&!summary.error&&!summary.isFetching&&item.can_decide===true} shipment={item.shipment_id} owner={me.id} onDone={refresh}/>)}
 {!summary.data.items.length&&<p>No overrun requests.</p>}<button disabled={offset===0||summary.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous</button><button disabled={!summary.data.hasMore||summary.isFetching||offset>=100000} onClick={()=>setOffset(offset+100)}>Next</button></>}
 </Page>
}

export function RecoveryPanel({onDone}:{onDone:()=>void}){
 const [offset,setOffset]=useState(0),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);const lock=useRef(false);
 const q=useQuery({queryKey:['overrun-commands',offset],queryFn:()=>overrun.commands(offset),retry:false});
 async function abandon(id:string,version:number,reason:string){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await overrun.abandon(id,version,reason);onDone()}catch(e){setError(e);void q.refetch()}finally{lock.current=false;setBusy(false)}}
 async function resume(id:string){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await overrun.run(id);onDone()}catch(e){setError(e);void q.refetch()}finally{lock.current=false;setBusy(false)}}
 return <Card title="My command recovery"><p>Commands are recorded on the server before execution. Only your own authorized commands appear here. Retry uses the original immutable intent and never changes its amount or evidence.</p>{q.isFetching&&<Loading/>}{q.error&&<ErrorNote error={q.error}/>}
 {!q.error&&q.data?.items.map(c=><section key={c.id}><p>{c.kind} · {c.target_id} · {c.created_at}</p><p>{String(c.payload.reason??'')}</p><p>{c.outcome?'Completed: '+c.outcome.status:'Prepared — outcome not recorded'}</p>{c.outcome&&('shortfallCents' in c.outcome?<p>Request {c.outcome.id} · Treasury shortfall {usd(c.outcome.shortfallCents)}</p>:<p>Abandonment reason: {c.outcome.reason}</p>)}{!c.outcome&&<button className="btn btn-secondary" disabled={busy||q.isFetching} onClick={()=>{if(window.confirm('Retry this exact recorded command?'))void resume(c.id)}}>Retry recorded command</button>}{!c.outcome&&<button className="btn btn-secondary" disabled={busy||q.isFetching} onClick={()=>{const reason=window.prompt('Abandon this unexecuted command? Enter a reason.');if(reason?.trim()&&reason.trim().length<=1000)void abandon(c.id,c.version,reason.trim())}}>Abandon unresolved command</button>}</section>)}
 {error!=null&&<ErrorNote error={error}/>}<button disabled={offset===0||q.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous commands</button><button disabled={!q.data?.hasMore||q.isFetching||offset>=100000} onClick={()=>setOffset(offset+100)}>Next commands</button></Card>
}
