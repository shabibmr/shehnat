import {useState,useRef} from 'react';
import {captureApiSession} from '../api/client';
import {useQuery,useQueryClient} from '@tanstack/react-query';
import {sales,validCents,type SalesKind,type SalesPayload,type EvidenceKind} from '../api/sales';
import {uuid} from '../api/overrun';
import {Card,ErrorNote,Loading} from '../components/ui';
export function decisionActions(kind:SalesKind,status:string,gate:boolean):string[]{
 if(kind==='receipt_decision')return status==='pending'?(gate?['confirm','reject','return']:['reject','return']):status==='returned'?['reject']:[];
 if(kind==='shortfall_decision')return status==='proposed'?['approve','reject']:status==='approved'?['reopen']:[];
 if(kind==='reservation_decision')return status==='proposed'?(gate?['approve','reject','cancel']:['reject','cancel']):status==='approved'?['cancel']:[];
 return [];
}
export function EvidenceDownload({shipment,doc}:{shipment:string;doc:string|null}){
 const [error,setError]=useState<unknown>(null),[busy,setBusy]=useState(false);
 if(!doc||!uuid(doc)||!uuid(shipment))return null;
 return <><button disabled={busy} onClick={()=>void(async()=>{setBusy(true);setError(null);try{const blob=await sales.evidence(shipment,doc);const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download='sale-evidence';a.click();setTimeout(()=>URL.revokeObjectURL(url),1000)}catch(e){setError(e)}finally{setBusy(false)}})()}>Download evidence</button>{error!=null&&<ErrorNote error={error}/>}</>;
}
export function CommandForm({kind,target,shipment,fixed,fields,actions,evidence,title,accounts,maxCents}:{kind:SalesKind;target:string;shipment:string;fixed?:SalesPayload;fields?:string[];actions?:string[];evidence?:EvidenceKind;title:string;accounts?:string[];maxCents?:string}){
 const client=useQueryClient();const access=useQuery({queryKey:['sales-access',kind,target],queryFn:()=>sales.access(kind,target),enabled:uuid(target),retry:false});
 const [values,setValues]=useState<Record<string,string>>({}),[file,setFile]=useState<File|null>(null),[doc,setDoc]=useState(''),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[confirmed,setConfirmed]=useState(false);
 const lock=useRef(false);const intent=useRef<{key:string;payload:SalesPayload}|null>(null);
 const set=(k:string,v:string)=>{setValues(x=>({...x,[k]:v}));setConfirmed(false)};
 async function run(fn:()=>Promise<void>){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await fn()}catch(e){setError(e)}finally{lock.current=false;setBusy(false);void client.invalidateQueries({queryKey:['sales-commands']})}}
 if(access.error||access.data?.allowed!==true||access.isFetching)return null;
 const valid=(fields??[]).every(k=>values[k]?.trim()&&(k!=='amountCents'||(validCents(values[k]??'')&&(!maxCents||(/^[0-9]+$/.test(maxCents)&&BigInt(values[k]??'0')<=BigInt(maxCents))))))&&(!evidence||uuid(doc))&&(!actions||actions.includes(values.action??''))&&(!accounts||accounts.includes(values.receivingAccountRef??''));
 async function submit(){const payload:SalesPayload={...fixed,...Object.fromEntries((fields??[]).map(k=>[k,(values[k]??'').trim()]))};if(actions)payload.action=values.action??'';if(evidence)payload.documentVersionId=doc;if(payload.receivedAt)payload.receivedAt=new Date(String(payload.receivedAt)).toISOString();if(intent.current&&JSON.stringify(intent.current.payload)!==JSON.stringify(payload))throw Error('Resolve the original command in recovery before changing this submission');intent.current??={key:crypto.randomUUID(),payload};const ensureSession=captureApiSession();const prepared=await sales.prepare(intent.current.key,kind,target,intent.current.payload);ensureSession();await sales.run(prepared.id);intent.current=null;setValues({});setDoc('');setConfirmed(false);void client.invalidateQueries({predicate:q=>String(q.queryKey[0]).startsWith('sales-')})}
 return <Card title={title}>{(fields??[]).map(k=><label key={k} className="field">{k==='amountCents'?'Amount (USD cents)':k}{k==='receivingAccountRef'&&accounts?<select disabled={busy} value={values[k]??''} onChange={e=>set(k,e.target.value)}><option value="">Select approved account</option>{accounts.map(a=><option key={a}>{a}</option>)}</select>:<input disabled={busy} maxLength={k==='reason'?1000:200} type={k==='invoiceDate'?'date':k==='receivedAt'?'datetime-local':'text'} value={values[k]??''} onChange={e=>set(k,e.target.value)}/>}</label>)}
 {actions&&<label className="field">Decision<select disabled={busy} value={values.action??''} onChange={e=>set('action',e.target.value)}><option value="">Select</option>{actions.map(a=><option key={a}>{a}</option>)}</select></label>}
 {evidence&&<><label className="field">Evidence<input type="file" disabled={busy} accept="application/pdf,image/jpeg,image/png" onChange={e=>{setFile(e.target.files?.[0]??null);setDoc('');setConfirmed(false)}}/></label><button disabled={busy||!file} onClick={()=>void run(async()=>{if(!file||file.size<1||file.size>5242880||!['application/pdf','image/jpeg','image/png'].includes(file.type))throw Error('Select PDF, JPEG or PNG up to 5 MB');const ensureSession=captureApiSession();const bytes=new Uint8Array(await file.arrayBuffer());ensureSession();let raw='';for(let i=0;i<bytes.length;i+=8192)raw+=String.fromCharCode(...bytes.subarray(i,i+8192));ensureSession();const result=await sales.upload(shipment,evidence,file.name,file.type,btoa(raw));if(result.scanStatus!=='clean'||!uuid(result.documentVersionId))throw Error('Evidence not clean');setDoc(result.documentVersionId);setConfirmed(false)})}>Upload and scan</button><p>{doc?'Clean evidence: '+doc:'Clean evidence required'}</p></>}
 <label><input type="checkbox" checked={confirmed} disabled={busy} onChange={e=>setConfirmed(e.target.checked)}/> Confirm exact command and evidence</label>
 {error!=null&&<ErrorNote error={error}/>}<button className="btn btn-primary" disabled={busy||!valid||!confirmed} onClick={()=>void run(submit)}>Submit {title}</button></Card>
}
export function SalesRecovery(){
 const client=useQueryClient(),[offset,setOffset]=useState(0),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null);const lock=useRef(false);
 const q=useQuery({queryKey:['sales-commands',offset],queryFn:()=>sales.commands(offset),retry:false});
 async function run(fn:()=>Promise<unknown>){if(lock.current)return;lock.current=true;setBusy(true);setError(null);try{await fn()}catch(e){setError(e)}finally{lock.current=false;setBusy(false);void client.invalidateQueries({predicate:q=>String(q.queryKey[0]).startsWith('sales-')})}}
 return <Card title="My sales command recovery">{q.isFetching&&<Loading/>}{q.error&&<ErrorNote error={q.error}/>}
 {!q.error&&q.data?.items.map(c=><section key={c.id}><p>{c.kind} · {c.target_id}</p><dl>{Object.entries(c.payload).map(([k,v])=><div key={k}><dt>{k}</dt><dd>{typeof v==='string'||typeof v==='number'?v:'—'}</dd></div>)}</dl><p>{c.outcome?'Resolved: '+String(c.outcome.status):'Prepared — not resolved'}</p>{!c.outcome&&<><button disabled={busy||q.isFetching} onClick={()=>{if(window.confirm('Run the exact recorded command?'))void run(()=>sales.run(c.id))}}>Retry recorded command</button><button disabled={busy||q.isFetching} onClick={()=>{const reason=window.prompt('Reason for abandoning this unresolved command');if(reason?.trim())void run(()=>sales.abandon(c.id,c.version,reason.trim()))}}>Abandon unresolved command</button></>}</section>)}
 {error!=null&&<ErrorNote error={error}/>}<button disabled={offset===0||q.isFetching} onClick={()=>setOffset(Math.max(0,offset-100))}>Previous commands</button><button disabled={!q.data?.hasMore||q.isFetching||offset>=100000} onClick={()=>setOffset(offset+100)}>Next commands</button></Card>
}

export function ReservationEvidence({id}:{id:string}){
 const q=useQuery({queryKey:['sales-reservation-context',id],queryFn:()=>sales.reservationContext(id),retry:false});
 return q.error?<ErrorNote error={q.error}/>:q.data?<EvidenceDownload shipment={q.data.shipmentId} doc={q.data.documentVersionId}/>:null;
}
