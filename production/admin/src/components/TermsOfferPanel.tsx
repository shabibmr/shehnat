import {useState} from 'react';
import {useMutation} from '@tanstack/react-query';
import {request} from '../api/client';
import type {paths} from '../api/schema';
import {Card,ErrorNote} from './ui';
import {usd} from '../lib/format';
import {termsOfferBody} from '../lib/termsOffer';
import type {ReviewCommandRunner} from '../lib/reviewCommandLock';
type Operation=paths['/api/v1/staff/listing-reviews/{id}/terms-offer']['post'];
type Receipt=Operation['responses'][200]['content']['application/json'];
export function TermsOfferPanel({id,version,disabled,runCommand,onOffered}:{id:string;version:number;disabled:boolean;runCommand:ReviewCommandRunner;onOffered:()=>Promise<void>}){
 const [manager,setManager]=useState(''),[investor,setInvestor]=useState(''),[minimum,setMinimum]=useState(''),[reason,setReason]=useState(''),[confirmed,setConfirmed]=useState(false);
 const body=termsOfferBody(version,manager,investor,minimum,reason);
 const mutation=useMutation({mutationFn:()=>runCommand(()=>{if(!body||!confirmed||disabled)throw Error('Review and confirm the current terms.');return request<Receipt>('POST',`/api/v1/staff/listing-reviews/${id}/terms-offer`,body);}),retry:false,onSuccess:onOffered,onError:()=>setConfirmed(false)});
 const busy=disabled||mutation.isPending||mutation.isSuccess;
 return <Card title="Offer revised terms"><p className="muted">Propose only the three supported financial terms. The Deal Broker must accept or decline; this does not approve a listing or execute funding.</p>
 <form onSubmit={e=>{e.preventDefault();if(body&&confirmed&&!busy)mutation.mutate();}}>
 <fieldset disabled={busy} onChange={()=>setConfirmed(false)}>
 <label className="field"><span className="label">Deal Broker capital (%) — 20–90</span><input inputMode="numeric" value={manager} onChange={e=>setManager(e.target.value)}/></label>
 <label className="field"><span className="label">Investor profit share (%) — 40–95</span><input inputMode="numeric" value={investor} onChange={e=>setInvestor(e.target.value)}/></label>
 <label className="field"><span className="label">Minimum investment (USD)</span><input inputMode="decimal" value={minimum} onChange={e=>setMinimum(e.target.value)}/></label>
 <label className="field"><span className="label">Reason (required)</span><textarea maxLength={1000} value={reason} onChange={e=>setReason(e.target.value)}/></label>
 </fieldset>
 {body&&<p>Offer: {body.managerCapitalPct}% capital, {body.investorProfitPct}% investor share, {usd(body.minimumInvestmentCents)} minimum.</p>}
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={!body||busy} onChange={e=>setConfirmed(e.target.checked)}/>Confirm the offer for this review version</label>
 <button type="submit" className="btn btn-primary" disabled={!body||!confirmed||busy}>Send revised terms</button>
 </form>{mutation.error&&<ErrorNote error={mutation.error}/>}</Card>;
}
