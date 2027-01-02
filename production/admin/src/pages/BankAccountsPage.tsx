import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {bankDetail,bankProof,bankQueue,decideBankAccount,type BankDetail,type BankStatus} from '../api/bankAccounts';
import {useMe} from '../auth/auth';
import {Page,Card,Loading,ErrorNote,Empty,Status} from '../components/ui';
import {EvidencePreview} from '../components/EvidencePreview';
import { ExportButtons } from '../components/ExportButtons';
import { bankAccountsReport } from '../lib/reports';

export function BankAccountsPage(){
 const me=useMe();
 const allowed=me.permissions.includes('bank.verify');
 const [status,setStatus]=useState<BankStatus>('pending');
 const [cursors,setCursors]=useState<(string|null)[]>([null]);
 const [selected,setSelected]=useState<string|null>(null);
 const after=cursors.at(-1)??null;
 const q=useQuery({queryKey:['bank-accounts',me.id,status,after],queryFn:()=>bankQueue(status,after),enabled:allowed,retry:false});
 const reset=(next:(string|null)[])=>{setSelected(null);setCursors(next);};
 if(!allowed)return <Page title="Bank accounts"><Empty>You do not have permission to check bank accounts.</Empty></Page>;
 return <Page title="Bank accounts">
  <p className="muted">Check each account against its proof document. Money can be sent only to a verified account. Opening an account is recorded in the audit log.</p>
  <label className="field"><span className="label">Status</span>
   <select value={status} onChange={e=>{const v=e.target.value;if(v==='pending'||v==='verified'||v==='rejected'||v==='returned'){setStatus(v);reset([null]);}}}>
    <option value="pending">Waiting for verification</option><option value="verified">Verified</option><option value="returned">Returned for correction</option><option value="rejected">Rejected</option>
   </select></label>
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Accounts">
   <ExportButtons report="bank-accounts" name="Bank accounts" build={() => bankAccountsReport(status)} />
   {q.data.items.length===0?<Empty>No accounts with this status.</Empty>:<div className="table-wrap"><table className="table">
    <thead><tr><th scope="col">Party</th><th scope="col">Bank</th><th scope="col">Country</th><th scope="col">Ending</th><th scope="col">Status</th><th scope="col">Actions</th></tr></thead>
    <tbody>{q.data.items.map(row=><tr key={row.id}><td><bdi>{row.partyName}</bdi> <span className="muted">{row.partyNumber}</span></td><td><bdi>{row.bankName}</bdi></td><td>{row.bankCountry}</td><td>{row.lastFour??'—'}</td><td><Status value={row.status}/></td>
     <td><button type="button" className="btn btn-secondary btn-sm" aria-label={`Open account of ${row.partyName} at ${row.bankName}`} onClick={()=>setSelected(row.id)}>Open</button></td></tr>)}</tbody>
   </table></div>}
   <button type="button" className="btn btn-secondary" disabled={cursors.length===1} onClick={()=>reset(cursors.slice(0,-1))}>Previous page</button>{' '}
   <button type="button" className="btn btn-secondary" disabled={!q.data.nextCursor} onClick={()=>reset([...cursors,q.data.nextCursor])}>Next page</button>
  </Card>}
  {selected&&<BankAccountReview key={selected} id={selected} onClose={()=>setSelected(null)}/>}
 </Page>;
}

function BankAccountReview({id,onClose}:{id:string;onClose:()=>void}){
 const me=useMe();const qc=useQueryClient();
 // Full account numbers are never cached after the panel closes.
 const q=useQuery({queryKey:['bank-account',me.id,id],queryFn:()=>bankDetail(id),retry:false,gcTime:0,staleTime:0,refetchOnWindowFocus:false});
 const [reason,setReason]=useState('');
 const [action,setAction]=useState<'verify'|'reject'|'return'|null>(null);
 const save=useMutation({
  mutationFn:({version,action}:{version:number;action:'verify'|'reject'|'return'})=>decideBankAccount(id,{version,action,reason:reason.trim()}),
  onSuccess:onClose,
  onSettled:()=>Promise.all([qc.invalidateQueries({queryKey:['bank-accounts',me.id]}),qc.invalidateQueries({queryKey:['bank-account',me.id,id]})]),
 });
 return <Card title="Check bank account">
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
   <BankAccountFacts account={q.data}/>
   {q.data.proofMimeType?<EvidencePreview load={()=>bankProof(id)} mime={q.data.proofMimeType} label="Bank proof document"/>:<p className="muted">No proof document is attached.</p>}
   {q.data.status==='pending'&&q.data.isActive&&<>
    <label className="field"><span className="label">Reason (required)</span><textarea rows={3} maxLength={1000} value={reason} disabled={save.isPending} onChange={e=>setReason(e.target.value)}/></label>
    {action===null?<>
     <button type="button" className="btn btn-primary" disabled={!reason.trim()||q.isFetching} onClick={()=>setAction('verify')}>Verify account</button>{' '}
     <button type="button" className="btn btn-secondary" disabled={!reason.trim()||q.isFetching} onClick={()=>setAction('return')}>Return for correction</button>{' '}
     <button type="button" className="btn btn-danger" disabled={!reason.trim()||q.isFetching} onClick={()=>setAction('reject')}>Reject account</button>
    </>:<div role="group" aria-label="Confirm decision">
     <p>{action==='verify'?'Money can then be sent to this account.':'The party will see your reason.'}</p>
     <button type="button" className={`btn ${action==='verify'?'btn-primary':'btn-danger'}`} disabled={!reason.trim()||save.isPending||q.isFetching} onClick={()=>save.mutate({version:q.data.version,action})}>Confirm: {action}</button>{' '}
     <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={()=>setAction(null)}>Back</button>
    </div>}
   </>}
  </>}
  {save.error&&<ErrorNote error={save.error}/>}
  <button type="button" className="btn btn-secondary" disabled={save.isPending} onClick={onClose}>Close</button>
 </Card>;
}

export function BankAccountFacts({account}:{account:BankDetail}){
 const rows:[string,string|null][]=[
  ['Party',`${account.partyName} (${account.partyNumber})`],['Legal name',account.partyLegalName],['Account holder',account.accountHolderName],
  ['Bank',account.bankName],['Bank branch',account.bankBranch??null],['Bank country',account.bankCountry],['IBAN',account.iban],['Account number',account.accountNumber],
  ['SWIFT/BIC',account.swiftCode],['Decision reason',account.decisionReason],
 ];
 return <dl className="details">
  {rows.map(([label,value])=><div key={label} className="details-row"><dt>{label}</dt><dd><bdi>{value??'—'}</bdi></dd></div>)}
  <div className="details-row"><dt>Status</dt><dd><Status value={account.status}/>{!account.isActive&&' Removed by the party'}</dd></div>
 </dl>;
}
