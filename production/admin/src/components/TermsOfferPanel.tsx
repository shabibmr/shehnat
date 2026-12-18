import {useState} from 'react';
import {useMutation} from '@tanstack/react-query';
import {ApiError} from '../api/client';
import {Card,ErrorNote} from './ui';
import {usd} from '../lib/format';
import {termsOfferBody,confirmTermsOffer,matchesTermsOfferConfirmation,submitConfirmedTermsOffer,TermsOfferReceiptError} from '../lib/termsOffer';
import type {ReviewCommandRunner} from '../lib/reviewCommandLock';
export function TermsOfferPanel({id,version,disabled,runCommand,onOffered}:{id:string;version:number;disabled:boolean;runCommand:ReviewCommandRunner;onOffered:()=>Promise<void>}){
 const [manager,setManager]=useState(''),[investor,setInvestor]=useState(''),[minimum,setMinimum]=useState(''),[reason,setReason]=useState(''),[confirmation,setConfirmation]=useState<ReturnType<typeof confirmTermsOffer>|null>(null),[uncertain,setUncertain]=useState(false);
 const body=termsOfferBody(version,manager,investor,minimum,reason);
 const confirmed=matchesTermsOfferConfirmation(confirmation,id,body);
 const mutation=useMutation({mutationFn:()=>runCommand(()=>{
  if(!body||!confirmed||disabled||uncertain)throw new ApiError(409,'stale_version');
  return submitConfirmedTermsOffer(id,body,confirmation);
 }),retry:false,onSuccess:onOffered,onError:error=>{
  setConfirmation(null);
  // The server may have committed even though its reply was lost/malformed.
  // Reconciliation is performed by runCommand; do not retry from this form.
  if(error instanceof TermsOfferReceiptError||!(error instanceof ApiError)||error.status>=500)setUncertain(true);
 }});
 const busy=disabled||mutation.isPending||mutation.isSuccess||uncertain;
 return <Card title="Offer revised terms"><p className="muted">Propose only the three supported financial terms. The Deal Broker must accept or decline; this does not approve a listing or execute funding.</p>
 <form onSubmit={e=>{e.preventDefault();if(body&&confirmed&&!busy)mutation.mutate();}}>
 <fieldset disabled={busy} onChange={()=>setConfirmation(null)}>
 <label className="field"><span className="label">Deal Broker capital (%) — 20–90</span><input inputMode="numeric" value={manager} onChange={e=>setManager(e.target.value)}/></label>
 <label className="field"><span className="label">Investor profit share (%) — 40–95</span><input inputMode="numeric" value={investor} onChange={e=>setInvestor(e.target.value)}/></label>
 <label className="field"><span className="label">Minimum investment (USD)</span><input inputMode="decimal" value={minimum} onChange={e=>setMinimum(e.target.value)}/></label>
 <label className="field"><span className="label">Reason (required)</span><textarea maxLength={1000} value={reason} onChange={e=>setReason(e.target.value)}/></label>
 </fieldset>
 {body&&<p>Offer: {body.managerCapitalPct}% capital, {body.investorProfitPct}% investor share, {usd(body.minimumInvestmentCents)} minimum.</p>}
 <label className="checkbox"><input type="checkbox" checked={confirmed} disabled={!body||busy} onChange={e=>setConfirmation(e.target.checked&&body?confirmTermsOffer(id,body):null)}/>Confirm the offer for this review version</label>
 <button type="submit" className="btn btn-primary" disabled={!body||!confirmed||busy}>Send revised terms</button>
 </form>{uncertain&&<p role="alert">The offer result could not be verified. Reload the current review before sending another offer.</p>}{mutation.error&&!uncertain&&<ErrorNote error={mutation.error}/>}</Card>;
}
