import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {api} from '../api/endpoints';
import {usd} from '../lib/format';
import {Card,ErrorNote,Loading,Status} from './ui';
export function ShareholderReviewPanel({id,reviewVersion}:{id:string;reviewVersion:number}){
 const qc=useQueryClient(),q=useQuery({queryKey:['shareholder-review',id],queryFn:()=>api.shareholderReview(id),retry:false});
 const [draft,setDraft]=useState<{version:number;buyer:string;waiver:boolean;reason:string}|null>(null);
 const r=q.data;
 const stale=!!draft&&(draft.version!==r?.version||draft.version!==reviewVersion);
 const valid=!!draft&&!!r&&r.canAuthorizeWaiver&&!stale&&(!draft.waiver||(!!draft.buyer&&(draft.buyer!==r.buyerPartyId||r.buyerEligible)))&&draft.reason.trim().length>0&&draft.reason.trim().length<=1000&&(r.canSelectBuyer?(draft.buyer===''||draft.buyer===r.buyerPartyId||r.candidates.some(c=>c.id===draft.buyer)):draft.buyer===(r.buyerPartyId??''));
 const save=useMutation({mutationFn:()=>{if(!valid||!draft)throw new Error('Review the current version and required fields.');return api.saveShareholderReview(id,{version:draft.version,...(draft.buyer?{buyerPartyId:draft.buyer}:{}),waiverRequested:draft.waiver,reason:draft.reason.trim()});},onSuccess:()=>setDraft(null),onSettled:async()=>{await qc.invalidateQueries({queryKey:['shareholder-review',id]});await qc.invalidateQueries({queryKey:['listing-review',id]});await qc.invalidateQueries({queryKey:['approvals']});await qc.invalidateQueries({queryKey:['staff-listings']});await qc.invalidateQueries({queryKey:['staff-listing']});}});
 if(q.isPending)return <Card title="Shareholder review"><Loading/></Card>;
 if(q.error)return <Card title="Shareholder review"><ErrorNote error={q.error}/></Card>;
 if(!r)return null;
 const busy=q.isFetching||save.isPending;
 return <Card title="Shareholder review">
 {r.shareholderListing&&<p><Status value="shareholder_listing"/></p>}
  {r.managerShareholder&&<p>Deal Broker: Shareholder</p>}
  <p>Buyer: {r.buyerPartyId?r.buyerName??r.buyerPartyId:'Not selected'} {r.buyerPartyId&&<Status value="shareholder"/>}</p>
 {r.buyerPartyId&&!r.buyerEligible&&<p role="alert">Selected buyer is no longer eligible. Owner must clear or replace the selection.</p>}
 <p>Deposit waiver: {r.waiverRequested?'Authorization recorded (not funded)':'Not requested'}</p>
 {r.shareholderListing&&<p className="muted">{r.financialExecutionEnabled?'Release gates enabled; approval still requires valid financial rules and eligible parties.':'Financial execution disabled; Shareholder approval is blocked.'}</p>}
 {r.waiverRequested&&<><p>Expected stand-in: {r.standInCents==null?'Unavailable — approved exact-cent terms required':usd(r.standInCents)}</p><p>Final approval must be by a different authorized staff member and immediately posts treasury funding if every check passes.</p></>}
 {r.canAuthorizeWaiver&&!draft&&<button className="btn btn-secondary" disabled={busy||r.version!==reviewVersion} onClick={()=>setDraft({version:r.version,buyer:r.buyerPartyId??'',waiver:r.waiverRequested,reason:''})}>Edit shareholder review</button>}
 {draft&&<>{stale&&<p role="alert">Review changed. Cancel and reload the latest version.</p>}
 {r.canSelectBuyer&&<label className="field"><span className="label">Shareholder Buyer</span><select value={draft.buyer} disabled={busy} onChange={e=>setDraft({...draft,buyer:e.target.value,waiver:false})}><option value="">No shareholder buyer</option>{r.buyerPartyId&&!r.candidates.some(c=>c.id===r.buyerPartyId)&&<option value={r.buyerPartyId}>{r.buyerName??r.buyerPartyId} (existing selection)</option>}{r.candidates.map(c=><option key={c.id} value={c.id}>{c.display_name??c.id}</option>)}</select></label>}
 {r.hasMore&&<p className="muted">First 100 eligible buyers shown.</p>}
 <label className="checkbox"><input type="checkbox" checked={draft.waiver} disabled={busy||!draft.buyer||(draft.buyer===r.buyerPartyId&&!r.buyerEligible)} onChange={e=>setDraft({...draft,waiver:e.target.checked})}/>Record proposed deposit waiver authorization</label>
 <label className="field"><span className="label">Audit reason (required)</span><textarea value={draft.reason} maxLength={1000} disabled={busy} onChange={e=>setDraft({...draft,reason:e.target.value})}/></label>
 <button className="btn btn-primary" disabled={busy||!valid} onClick={()=>save.mutate()}>Confirm review record</button>{' '}<button className="btn btn-secondary" disabled={save.isPending} onClick={()=>setDraft(null)}>Cancel</button></>}
 {save.error&&<ErrorNote error={save.error}/>}</Card>;
}
