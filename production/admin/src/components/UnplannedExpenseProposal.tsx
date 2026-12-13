import {useRef,useState} from 'react';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {Link} from 'react-router';
import {useMe} from '../auth/auth';
import {captureApiSession} from '../api/client';
import {overrun} from '../api/overrun';
import {buildExpenseIntent,decodeExpenseIntent,proposeUnplannedExpense,type ExpenseIntent} from '../api/unplannedExpense';
import {draftKey,isDraftOwner} from '../lib/draftStorage';
import {usd} from '../lib/format';
import {ErrorNote} from './ui';
import {ExpenseEvidencePanel} from './ExpenseEvidencePanel';
function Form({shipmentId,owner,refreshing}:{shipmentId:string;owner:string;refreshing:boolean}){
 const qc=useQueryClient(),storageKey=draftKey(owner,'unplanned-expense:'+shipmentId);
 const [restored]=useState(()=>{try{if(!isDraftOwner(sessionStorage,owner))return {intent:null,invalid:true};const raw=sessionStorage.getItem(storageKey);return {intent:raw===null?null:decodeExpenseIntent(JSON.parse(raw),shipmentId),invalid:false};}catch{return {intent:null,invalid:true};}});
 const [pending,setPending]=useState<ExpenseIntent|null>(restored.intent),[category,setCategory]=useState(''),[description,setDescription]=useState(''),[amount,setAmount]=useState(''),[evidence,setEvidence]=useState(''),[confirmed,setConfirmed]=useState(false),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<string|null>(null);
 const lock=useRef(false);
 const [uploadBusy,setUploadBusy]=useState(false);
 let draft:ExpenseIntent|null=null;
 try{draft=buildExpenseIntent(shipmentId,'01900000-0000-7000-8000-000000000001',category,description,amount,evidence);}catch{/* incomplete */}
 const intent=pending??draft;
 async function submit(){
  if(lock.current||uploadBusy||refreshing||restored.invalid||!confirmed||!intent)return;
  lock.current=true;setBusy(true);setError(null);
  try{if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   const ensure=captureApiSession(),saved=pending??buildExpenseIntent(shipmentId,crypto.randomUUID(),category,description,amount,evidence);
   sessionStorage.setItem(storageKey,JSON.stringify(saved));setPending(saved);
   const result=await proposeUnplannedExpense(saved);ensure();
   if(!isDraftOwner(sessionStorage,owner))throw Error('Staff session changed');
   sessionStorage.removeItem(storageKey);setPending(null);setConfirmed(false);setReceipt(result.id+' · '+result.status);setCategory('');setDescription('');setAmount('');setEvidence('');
   await Promise.all([qc.invalidateQueries({queryKey:['shipment-expenses',shipmentId]}),qc.invalidateQueries({queryKey:['overrun-discovery']})]);
  }catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 }
 return <section aria-label="Unplanned expense proposal"><h3>Propose unplanned expense</h3><p>Use an active expense category and clean shipment evidence. The server checks eligibility and evidence. Unplanned expenses require the existing overrun review and execution workflow; executed overrun approval is atomic and this form cannot pay an expense.</p>
 {restored.invalid?<p role="alert">Saved request cannot be verified. Reconcile it before submitting.</p>:<>
 {pending?<div><p>Recover exact saved proposal for {usd(pending.body.amountCents)}.</p><p>{pending.body.description} · Category {pending.body.categoryId} · Evidence {pending.body.documentVersionId}</p></div>:<fieldset disabled={busy||refreshing}><legend>Expense details</legend>
 <label className="field"><span className="label">Active expense category UUID</span><input maxLength={36} value={category} onChange={e=>{setCategory(e.target.value);setConfirmed(false);}}/></label>
 <label className="field"><span className="label">Description</span><textarea maxLength={1000} value={description} onChange={e=>{setDescription(e.target.value);setConfirmed(false);}}/></label>
 <label className="field"><span className="label">Amount (USD)</span><input inputMode="decimal" value={amount} maxLength={24} onChange={e=>{setAmount(e.target.value);setConfirmed(false);}}/></label>
 <ExpenseEvidencePanel shipmentId={shipmentId} owner={owner} disabled={busy||refreshing} onBusy={setUploadBusy} onSelect={id=>{setEvidence(id);setConfirmed(false);}}/>
 <label className="field"><span className="label">Clean expense evidence version UUID</span><input disabled={uploadBusy} maxLength={36} value={evidence} onChange={e=>{setEvidence(e.target.value);setConfirmed(false);}}/></label>
 </fieldset>}
 {intent&&<p>Proposal amount: {usd(intent.body.amountCents)} · Planned budget: {usd('0')}</p>}
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={!intent||busy||refreshing||uploadBusy} onChange={e=>setConfirmed(e.target.checked)}/>Confirm expense proposal, category and evidence</label>
 <button type="button" className="btn btn-primary" disabled={!intent||!confirmed||busy||refreshing||uploadBusy} onClick={()=>void submit()}>{pending?'Recover same expense':'Submit proposal'}</button>
 </>}
 {error!==null&&<ErrorNote error={error}/>} {receipt&&<p role="status">Server receipt: {receipt}</p>}
 </section>;
}
export function UnplannedExpenseProposal({shipmentId,refreshing}:{shipmentId:string;refreshing:boolean}){
 const me=useMe(),cap=useQuery({queryKey:['overrun-capabilities'],queryFn:overrun.capabilities,retry:false});
 if(cap.error||!cap.data)return null;
 return <>{cap.data.operations===true&&<Form key={me.id+':'+shipmentId} shipmentId={shipmentId} owner={me.id} refreshing={refreshing||cap.isFetching}/>}
 {(cap.data.operations===true||cap.data.finance===true)&&<p>Review funding and overrun evidence in <Link to="/overrun">Overrun funding</Link>. Expense decisions and payment are not exposed by this proposal panel.</p>}</>;
}
