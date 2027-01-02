import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {deals,type Payout,type PayoutProposal} from '../api/deals';
import {dateTime,humanize,usd} from '../lib/format';
import {Rows} from './DealEscrow';
import {Card,ErrorNote,Loading,Status} from './ui';
import '../styles/deals.css';

const blockerText:Record<string,string>={
 listing_not_live:'The opportunity is not live.',rule_not_approved:'Its financial rule is not approved.',rule_not_payable:'Its financial rule cannot be paid out.',
 shareholder_policy_unresolved:'This is an Equity Shareholder deal. It is settled through the Shareholder route.',
 shipment_resolution_incomplete:'The shipment is not finished: every step must be done, the goods sold and the sale settled.',
 contribution_review_required:'A contribution was refunded or needs review.',pending_amendment_review:'A plan change is waiting for review.',
 amendment_evidence_mismatch:'The plan changes do not match their evidence.',effective_plan_evidence_mismatch:'The shipment plan does not match its evidence.',
 source_journal_mismatch:'A payment does not match its ledger entry.',outstanding_obligations:'Money is still owed or waiting for a decision.',
 escrow_mismatch:'The escrow balance does not match the receipts and payments.',unresolved_expense:'An expense is unpaid or waiting for a decision.',
 expense_evidence_invalid:'An expense is missing valid evidence.',
};
const payeeKinds:Record<string,string>={service_fee:'Platform fee',manager_share:'Broker share',capital_and_result:'Capital and result',treasury_capital_and_result:'Capital and result'};

export function PayoutView({data,busy,onPropose,onDecide,onPay}:{data:Payout;busy:boolean;onPropose:()=>void;onDecide:(p:PayoutProposal,action:'approve'|'return',reason:string)=>void;onPay:(p:PayoutProposal)=>void}){
 const [reason,setReason]=useState(''),c=data.calculation,p=data.proposal;
 return <>
  {data.blockers.length>0&&<Card title="Before the payout"><ul className="list">{data.blockers.map(b=><li key={b}>{blockerText[b]??humanize(b)}</li>)}</ul></Card>}
  {c&&<Card title="Calculation"><Rows rows={[['Sales received',usd(c.salesReceivedCents)],['Expenses paid',usd(c.expensesPaidCents)],['Result before fee',usd(c.grossCents)],['Platform fee',usd(c.feeCents)],['Result after fee',usd(c.netCents)],
   ['Broker share',usd(c.brokerShareCents)],['Shared by all capital',usd(c.investorPoolCents)],['Capital',usd(c.capitalCents)],['Total to pay out',<strong>{usd(c.payoutCents)}</strong>]]}/></Card>}
  <Card title="Payout">
   {p?<>
    <p><Status value={p.state}/> Proposed {dateTime(p.proposedAt)} by {p.proposedByYou?'you':p.proposedByName??'staff'}.
     {p.decidedAt&&<> {p.state==='returned'?'Returned':'Approved'} {dateTime(p.decidedAt)} by {p.decidedByName??'staff'}.</>}{p.paidAt&&<> Paid {dateTime(p.paidAt)} by {p.paidByName??'staff'}.</>}</p>
    {p.decisionReason&&<p>Reason: {p.decisionReason}</p>}
    {p.state==='stale'&&<p>The deal changed after this was proposed. Propose the payout again.</p>}
    {p.payees&&<div className="table-wrap"><table className="table deal-list"><thead><tr>{['Paid to','As','Amount','Capital','Profit or loss'].map(h=><th scope="col" key={h}>{h}</th>)}</tr></thead>
     <tbody>{p.payees.map((x,i)=><tr key={i}><td className="deal-name"><bdi>{x.name??'Shehnat'}</bdi></td><td>{payeeKinds[x.kind]??humanize(x.kind)}</td><td className="num">{usd(x.amountCents)}</td><td className="num">{usd(x.capitalCents)}</td><td className="num">{usd(x.resultCents)}</td></tr>)}</tbody></table></div>}
   </>:<p className="muted">No payout has been proposed.</p>}
   {data.canPropose&&<div className="deal-actions"><button type="button" className="btn btn-primary" disabled={busy} onClick={onPropose}>Propose payout</button></div>}
   {p?.state==='proposed'&&!data.canDecide&&<p className="muted">{p.proposedByYou?'A different person in finance must approve it.':'Waiting for finance to approve it.'}</p>}
   {p&&data.canDecide&&<form className="card-form" onSubmit={e=>e.preventDefault()}>
    {!data.approvalEnabled&&<p>Payout approval is switched off. You can only return this proposal.</p>}
    {data.approvalEnabled&&!data.paymentEnabled&&<p>Payment is switched off. Approving will not pay anyone yet.</p>}
    <label className="field"><span className="label">Reason (required)</span><textarea rows={2} maxLength={1000} value={reason} onChange={e=>setReason(e.target.value)}/></label>
    <div className="deal-actions">
     <button type="button" className="btn btn-primary" disabled={busy||!data.approvalEnabled||!reason.trim()} onClick={()=>onDecide(p,'approve',reason.trim())}>{data.paymentEnabled?'Approve and pay':'Approve'}</button>
     <button type="button" className="btn btn-secondary" disabled={busy||!reason.trim()} onClick={()=>onDecide(p,'return',reason.trim())}>Return</button>
    </div>
   </form>}
   {p?.state==='approved'&&<p><strong>Approved, not paid.</strong>{!data.paymentEnabled&&' Payment is switched off.'}</p>}
   {p&&data.canPay&&<div className="deal-actions"><button type="button" className="btn btn-primary" disabled={busy} onClick={()=>onPay(p)}>Pay everyone</button></div>}
  </Card>
 </>;
}

export function PayoutPanel({id}:{id:string}){
 const qc=useQueryClient(),q=useQuery({queryKey:['deal-payout',id],queryFn:()=>deals.payout(id),retry:false});
 // Always show the server's state afterwards: an approval can succeed when the payment after it does not.
 const m=useMutation({mutationFn:(run:()=>Promise<unknown>)=>run(),retry:false,onSettled:()=>Promise.all([qc.invalidateQueries({queryKey:['deal-payout',id]}),qc.invalidateQueries({queryKey:['deal',id]}),qc.invalidateQueries({queryKey:['deal-escrow']}),qc.invalidateQueries({queryKey:['staff-listing',id]})])});
 if(q.isPending)return <Loading/>;
 if(q.error)return <ErrorNote error={q.error}/>;
 const data=q.data;
 return <>
  {m.error&&<ErrorNote error={m.error}/>}
  <PayoutView key={data.proposal?.id} data={data} busy={m.isPending||q.isFetching} onPropose={()=>m.mutate(()=>deals.proposePayout(id,data.revision))}
   onDecide={(p,action,reason)=>m.mutate(async()=>{await deals.decidePayout(id,p,action,reason);if(action==='approve'&&data.paymentEnabled)await deals.payPayout(id,p.id);})}
   onPay={p=>m.mutate(()=>deals.payPayout(id,p.id))}/>
 </>;
}
