import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {decideTopup,fundingProof,fundingQueue,recordTopup,topupDetail,topupList,topupOptions,topupParties,topupProof,uploadTopupProof,reversalQueue,type FundingRequest,type TopupDetail,type TopupParty,type TopupStatus} from '../api/manualTopups';
import {useMe} from '../auth/auth';
import {Page,Card,Loading,ErrorNote,Empty,Status} from '../components/ui';
import {EvidencePreview} from '../components/EvidencePreview';
import {dateTime,usd,usdToCents} from '../lib/format';
import {base64,isProofType,validProof} from '../lib/proofFile';
import {TopupReversal} from './TopupReversal';
import { ExportButtons } from '../components/ExportButtons';
import { topupsReport } from '../lib/reports';

export function ManualTopupsPage(){
 const me=useMe();
 const allowed=me.permissions.includes('treasury.manage');
 const options=useQuery({queryKey:['topup-options',me.id],queryFn:topupOptions,enabled:allowed,retry:false});
 const [status,setStatus]=useState<TopupStatus>('pending');
 const [cursors,setCursors]=useState<(string|null)[]>([null]);
 const [selected,setSelected]=useState<string|null>(null);
 const after=cursors.at(-1)??null;
 const q=useQuery({queryKey:['topups',me.id,status,after],queryFn:()=>topupList(status,after),enabled:allowed,retry:false});
 const reset=(next:(string|null)[])=>{setSelected(null);setCursors(next);};
 if(!allowed)return <Page title="Bank top-ups"><Empty>You do not have permission to record bank top-ups.</Empty></Page>;
 return <Page title="Bank top-ups">
  <p className="muted">Record money received in the company bank account. The Wallet is credited only after a different staff member approves the entry.</p>
  {options.error&&<ErrorNote error={options.error}/>}
  {options.data&&!options.data.enabled&&<div className="status status-warning" role="status"><span className="status-word">Switched off</span> Recording and approving bank top-ups is not enabled.</div>}
  {options.data?.enabled&&<RecordTopup accounts={options.data.receivingAccounts} ownerAt={options.data.ownerApprovalCents}/>}
  <ReversalQueue onOpen={setSelected}/>
  <label className="field"><span className="label">Status</span>
   <select value={status} onChange={e=>{const v=e.target.value;if(v==='pending'||v==='approved'||v==='rejected'){setStatus(v);reset([null]);}}}>
    <option value="pending">Waiting for approval</option><option value="approved">Approved</option><option value="rejected">Rejected</option>
   </select></label>
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Entries">
   <ExportButtons report="bank-topups" name="Bank top-ups" build={() => topupsReport(status, me.id)} />
   {q.data.items.length===0?<Empty>No entries with this status.</Empty>:<div className="table-wrap"><table className="table">
    <thead><tr><th scope="col">Party</th><th scope="col">Amount</th><th scope="col">Bank reference</th><th scope="col">Received</th><th scope="col">Recorded by</th><th scope="col">Actions</th></tr></thead>
    <tbody>{q.data.items.map(row=><tr key={row.id}><td><bdi>{row.partyName}</bdi> <span className="muted">{row.partyNumber}</span></td><td>{usd(row.amountCents)}{row.reversed&&<span className="muted"> Reversed</span>}</td><td><bdi>{row.bankReference}</bdi></td><td>{row.receivedOn}</td><td>{row.recordedBy===me.id?'You':'Another staff member'}</td>
     <td><button type="button" className="btn btn-secondary btn-sm" aria-label={`Open ${usd(row.amountCents)} from ${row.partyName}`} onClick={()=>setSelected(row.id)}>Open</button></td></tr>)}</tbody>
   </table></div>}
   <button type="button" className="btn btn-secondary" disabled={cursors.length===1} onClick={()=>reset(cursors.slice(0,-1))}>Previous page</button>{' '}
   <button type="button" className="btn btn-secondary" disabled={!q.data.nextCursor} onClick={()=>reset([...cursors,q.data.nextCursor])}>Next page</button>
  </Card>}
  {selected&&<TopupReview key={selected} id={selected} onClose={()=>setSelected(null)}/>}
 </Page>;
}

function ReversalQueue({onOpen}:{onOpen:(id:string)=>void}){
 const me=useMe();
 const q=useQuery({queryKey:['topup-reversals',me.id],queryFn:reversalQueue,retry:false});
 if(q.error)return <ErrorNote error={q.error}/>;
 if(!q.data?.items.length)return null;
 return <Card title="Reversals waiting for approval"><ul className="list">
  {q.data.items.map(x=><li key={x.id} className="list-row"><span>{usd(x.amountCents)} · <bdi>{x.partyName}</bdi> · <bdi>{x.bankReference}</bdi>{x.requestedByYou?' · requested by you':''}{x.insufficientFunds?<strong> · Wallet is short: owner to follow up</strong>:null}</span>
   <button type="button" className="btn btn-secondary btn-sm" aria-label={`Open reversal of ${usd(x.amountCents)} for ${x.partyName}`} onClick={()=>onOpen(x.topupId)}>Open</button></li>)}
 </ul></Card>;
}

function RecordTopup({accounts,ownerAt}:{accounts:string[];ownerAt:string}){
 const me=useMe();const qc=useQueryClient();
 const [search,setSearch]=useState('');
 const [submitted,setSubmitted]=useState('');
 const [party,setParty]=useState<TopupParty|null>(null);
 const [form,setForm]=useState({amount:'',account:'',reference:'',payer:'',received:''});
 const [file,setFile]=useState<File|null>(null);
 // A retry of the same entry must reuse its proof and key, so it is recorded once.
 const [attempt,setAttempt]=useState<{key:string;proof:string|null}>(()=>({key:crypto.randomUUID(),proof:null}));
 const [done,setDone]=useState(false);
 const parties=useQuery({queryKey:['topup-parties',me.id,submitted],queryFn:()=>topupParties(submitted),enabled:submitted.length>=2,retry:false});
 const inbox=useQuery({queryKey:['funding-requests',me.id],queryFn:fundingQueue,retry:false});
 const changed=(keepProof:boolean)=>{setDone(false);setAttempt(a=>({key:crypto.randomUUID(),proof:keepProof?a.proof:null}));save.reset();};
 const cents=usdToCents(form.amount);
 const fileOk=validProof(file)||!!attempt.proof;
 const complete=!!party&&!party.blockedReason&&!!cents&&BigInt(cents)>0n&&fileOk&&!!form.account&&!!form.reference.trim()&&!!form.payer.trim()&&!!form.received;
 const save=useMutation({
  mutationFn:async()=>{
   if(!party||!cents)throw new Error('Complete the form.');
   let proof=attempt.proof;
   if(!proof){
    if(!file||!isProofType(file.type))throw new Error('Complete the form.');
    proof=(await uploadTopupProof({partyId:party.id,filename:file.name,mimeType:file.type,base64:await base64(file)})).documentVersionId;
    setAttempt(a=>({...a,proof}));
   }
   return recordTopup({partyId:party.id,amountCents:cents,receivingAccountRef:form.account,bankReference:form.reference.trim(),payerName:form.payer.trim(),receivedOn:form.received,proofDocumentVersionId:proof},attempt.key);
  },
  onSuccess:async()=>{
   setParty(null);setSearch('');setSubmitted('');setForm({amount:'',account:'',reference:'',payer:'',received:''});setFile(null);
   setAttempt({key:crypto.randomUUID(),proof:null});setDone(true);
   await qc.invalidateQueries({queryKey:['topups',me.id]});
   await qc.invalidateQueries({queryKey:['funding-requests',me.id]});
  },
 });
 const useRequest=(item:FundingRequest)=>{
  setParty({id:item.partyId,displayName:item.partyName,legalName:item.partyLegalName,partyNumber:item.partyNumber,blockedReason:null});
  setSearch('');setSubmitted('');setFile(null);setDone(false);
  setForm({amount:dollars(item.amountCents),account:item.receivingAccountRef,reference:item.paymentReference,payer:'',received:''});
  setAttempt({key:crypto.randomUUID(),proof:item.proofDocumentVersionId});
  save.reset();
 };
 const field=(name:keyof typeof form,label:string,type='text',max=200)=><label className="field"><span className="label">{label}</span>
  <input type={type} maxLength={max} value={form[name]} disabled={save.isPending} onChange={e=>{setForm(f=>({...f,[name]:e.target.value}));changed(true);}}/></label>;
 return <Card title="Record a bank transfer">
  {inbox.error&&<ErrorNote error={inbox.error}/>}
  {!!inbox.data?.items.length&&<div>
   <p className="muted">Investors who already uploaded proof. Open the proof, then record the payer name and the date you see on it. Recording does not credit the wallet.</p>
   <ul className="list">{inbox.data.items.map(item=><li key={item.id} className="list-row">
    <span><bdi>{item.partyName}</bdi> · {usd(item.amountCents)} · <bdi>{item.paymentReference}</bdi></span>
    <EvidencePreview load={()=>fundingProof(item.id)} mime={item.proofMimeType} label={`Proof from ${item.partyName}`}/>
    <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={()=>useRequest(item)}>Use this transfer</button>
   </li>)}</ul>
  </div>}
  <form onSubmit={e=>{e.preventDefault();setSubmitted(search.trim());}}>
   <label className="field"><span className="label">Find the party by name or number</span><input value={search} maxLength={100} onChange={e=>setSearch(e.target.value)}/></label>
   <button type="submit" className="btn btn-secondary" disabled={search.trim().length<2}>Search</button>
  </form>
  {parties.error&&<ErrorNote error={parties.error}/>}
  {parties.data&&!party&&(parties.data.items.length===0?<Empty>No Investor or Deal Broker matches.</Empty>:<ul>
   {parties.data.items.map(p=><li key={p.id}><button type="button" className="btn btn-secondary btn-sm" disabled={!!p.blockedReason} onClick={()=>{setParty(p);setFile(null);changed(false);}}>
    {p.displayName} · {p.legalName} · {p.partyNumber}</button>{p.blockedReason&&<span className="muted"> Cannot be credited now</span>}</li>)}
  </ul>)}
  {party&&<>
   <p>Crediting <strong><bdi>{party.displayName}</bdi></strong> (legal name <bdi>{party.legalName}</bdi>, {party.partyNumber}){' '}
    <button type="button" className="btn btn-secondary btn-sm" disabled={save.isPending} onClick={()=>{setParty(null);setFile(null);changed(false);}}>Change party</button></p>
   <p className="muted">Record only transfers from the party’s own account. Return third-party transfers. Enter the amount that arrived, in USD.</p>
   {field('amount','Amount received (USD)')}
   {cents&&BigInt(cents)>=BigInt(ownerAt)&&<p className="muted">This amount needs the owner’s approval.</p>}
   <label className="field"><span className="label">Company receiving account</span>
    <select value={form.account} disabled={save.isPending} onChange={e=>{setForm(f=>({...f,account:e.target.value}));changed(true);}}>
     <option value="">Select</option>{accounts.map(a=><option key={a} value={a}>{a}</option>)}
    </select></label>
   {field('reference','Bank reference')}
   {field('payer','Payer name on the statement')}
   {field('received','Date received','date')}
   {attempt.proof&&!file?<p className="muted" role="status">Using the proof the investor uploaded. Type the payer name and the date from that proof.</p>:<>
    <label className="field"><span className="label">Proof (PDF, JPEG or PNG, up to 5 MiB)</span>
     <input type="file" accept=".pdf,.jpg,.jpeg,.png" disabled={save.isPending} onChange={e=>{setFile(e.target.files?.[0]??null);changed(false);}}/></label>
    {file&&!validProof(file)&&<p role="alert" className="error-text">Choose a PDF, JPEG or PNG file up to 5 MiB.</p>}
   </>}
   <button type="button" className="btn btn-primary" disabled={!complete||save.isPending} onClick={()=>save.mutate()}>{save.isPending?'Saving…':'Record for approval'}</button>
  </>}
  {save.error&&<ErrorNote error={save.error}/>}
  {done&&<p role="status">Recorded. A different staff member must approve it before the Wallet is credited.</p>}
 </Card>;
}

function TopupReview({id,onClose}:{id:string;onClose:()=>void}){
 const me=useMe();const qc=useQueryClient();
 const q=useQuery({queryKey:['topup',me.id,id],queryFn:()=>topupDetail(id),retry:false,staleTime:0,refetchOnWindowFocus:false});
 const [reason,setReason]=useState('');
 const [action,setAction]=useState<'approve'|'reject'|null>(null);
 const [payerConfirmed,setPayerConfirmed]=useState(false);
 const save=useMutation({
  mutationFn:({version,action}:{version:number;action:'approve'|'reject'})=>decideTopup(id,{version,action,reason:reason.trim(),...(action==='approve'?{payerNameConfirmed:payerConfirmed}:{})}),
  onSuccess:onClose,
  onSettled:()=>Promise.all([qc.invalidateQueries({queryKey:['topups',me.id]}),qc.invalidateQueries({queryKey:['topup',me.id,id]})]),
 });
 const busy=save.isPending||q.isFetching;
 return <Card title="Check bank transfer">
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
   <TopupFacts entry={q.data}/>
   <EvidencePreview load={()=>topupProof(id)} mime={q.data.proofMimeType} label="Transfer proof"/>
   {q.data.status==='approved'&&<TopupReversal topupId={id} amountCents={q.data.amountCents} partyName={q.data.partyName}/>}
   {q.data.canDecide&&<>
    <label className="field"><span className="label">Reason (required to reject)</span><textarea rows={3} maxLength={1000} value={reason} disabled={save.isPending} onChange={e=>setReason(e.target.value)}/></label>
    {q.data.canApprove&&<label className="checkbox"><input type="checkbox" checked={payerConfirmed} disabled={save.isPending} onChange={e=>{setPayerConfirmed(e.target.checked);setAction(null);}}/><span>I checked the proof: the name on it is the account holder’s own, <bdi>{q.data.partyLegalName}</bdi>.</span></label>}
    {action===null?<>
     <button type="button" className="btn btn-primary" disabled={!q.data.canApprove||!payerConfirmed||busy} onClick={()=>setAction('approve')}>Approve and credit</button>{' '}
     <button type="button" className="btn btn-danger" disabled={!reason.trim()||busy} onClick={()=>setAction('reject')}>Reject</button>
    </>:<div role="group" aria-label="Confirm decision">
     <p>{action==='approve'?`${usd(q.data.amountCents)} will be added to the Wallet of ${q.data.partyName}.`:'No money moves. The entry is closed.'}</p>
     <button type="button" className={`btn ${action==='approve'?'btn-primary':'btn-danger'}`} disabled={busy||(action==='reject'&&!reason.trim())} onClick={()=>save.mutate({version:q.data.version,action})}>Confirm: {action}</button>{' '}
     <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={()=>setAction(null)}>Back</button>
    </div>}
   </>}
  </>}
  {save.error&&<ErrorNote error={save.error}/>}
  <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={onClose}>Close</button>
 </Card>;
}

function dollars(cents:string){
 const v=BigInt(cents);
 return `${v/100n}.${(v%100n).toString().padStart(2,'0')}`;
}

export function TopupFacts({entry}:{entry:TopupDetail}){
 const rows:[string,string][]=[
  ['Party',`${entry.partyName} (${entry.partyNumber})`],['Legal name',entry.partyLegalName],['Payer name',entry.payerName],
  ['Amount',usd(entry.amountCents)],['Receiving account',entry.receivingAccountRef],['Bank reference',entry.bankReference],
  ['Date received',entry.receivedOn],['Recorded',dateTime(entry.recordedAt)],['Decided',dateTime(entry.decidedAt)],['Decision reason',entry.decisionReason??'—'],
 ];
 const note=entry.status!=='pending'?null:
  entry.recordedByYou?'You recorded this entry. A different staff member must approve or reject it.':
  entry.blockedReason?'This party cannot be credited now.':
  entry.ownerApprovalRequired&&!entry.canApprove?'Only the owner can approve this amount.':null;
 return <>
  <dl className="details">
   {rows.map(([label,value])=><div key={label} className="details-row"><dt>{label}</dt><dd><bdi>{value}</bdi></dd></div>)}
   <div className="details-row"><dt>Status</dt><dd><Status value={entry.status}/></dd></div>
  </dl>
  {note&&<p className="muted" role="status">{note}</p>}
 </>;
}
