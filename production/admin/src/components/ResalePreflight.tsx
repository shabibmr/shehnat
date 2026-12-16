import {useState,useRef} from 'react';
import {captureApiSession} from '../api/client';
import {resalePreflight,validResaleInput,type ResaleInput,type ResaleResult} from '../api/amendmentCommands';
import {ErrorNote} from './ui';
import {usd} from '../lib/format';
export function ResalePreflight({incidentId,version,refreshing}:{incidentId:string;version:number;refreshing:boolean}){
 const [mode,setMode]=useState<'party'|'name'>('party'),[buyer,setBuyer]=useState(''),[country,setCountry]=useState(''),[amount,setAmount]=useState(''),[doc,setDoc]=useState(''),[busy,setBusy]=useState(false),[error,setError]=useState<unknown>(null),[receipt,setReceipt]=useState<{fingerprint:string;result:ResaleResult}|null>(null);
 const lock=useRef(false);
 const body:ResaleInput={version,buyerCountryId:country.trim(),amountCents:amount.trim(),documentVersionId:doc.trim(),...(mode==='party'?{buyerPartyId:buyer.trim()}:{buyerName:buyer.trim()})};
 const fingerprint=JSON.stringify(body);
 const valid=validResaleInput(body);
 async function check(){
  if(lock.current||refreshing||!valid)return;
  lock.current=true;setBusy(true);setError(null);setReceipt(null);
  try{const ensure=captureApiSession();const result=await resalePreflight(incidentId,body);ensure();setReceipt({fingerprint,result});}catch(e){setError(e);}finally{lock.current=false;setBusy(false);}
 }
 const result=receipt?.fingerprint===fingerprint&&!refreshing?receipt.result:null;
 return <section aria-label="Resale preparation"><h3>Resale preflight · version {version}</h3><p>Screen a replacement buyer, country and clean invoice only. This is not resale approval, execution or identity verification.</p>
 <fieldset disabled={busy||refreshing}><legend>Replacement buyer</legend><label className="field">Buyer reference<select value={mode} onChange={e=>{setMode(e.target.value as 'party'|'name');setBuyer('');setReceipt(null);}}><option value="party">Existing party UUID</option><option value="name">New buyer name</option></select></label>
 <label className="field">Buyer<input maxLength={mode==='party'?36:200} value={buyer} onChange={e=>{setBuyer(e.target.value);setReceipt(null);}}/></label>
 <label className="field">Country UUID<input maxLength={36} value={country} onChange={e=>{setCountry(e.target.value);setReceipt(null);}}/></label>
 <label className="field">Exact resale amount in cents<input inputMode="numeric" maxLength={12} value={amount} onChange={e=>{setAmount(e.target.value);setReceipt(null);}}/></label>
 <label className="field">Clean sale invoice document version UUID<input maxLength={36} value={doc} onChange={e=>{setDoc(e.target.value);setReceipt(null);}}/></label>
 <button type="button" className="btn btn-primary" disabled={!valid} onClick={()=>void check()}>Check resale preflight</button></fieldset>
 {error!==null&&<ErrorNote error={error}/>}
 {result&&<div role="status"><p>Preflight passed: {usd(result.amountCents)} · country and invoice screened.</p><p>Buyer identity verification required. {result.knownShareholderBuyer?'Shareholder buyer: independent owner and market price review required.':'Shareholder buyer not identified by this check.'} Financial execution not authorized.</p></div>}
 </section>;
}
