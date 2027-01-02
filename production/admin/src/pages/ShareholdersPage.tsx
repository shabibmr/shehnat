import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {api,type ShareholderCandidate} from '../api/endpoints';
import {useMe} from '../auth/auth';
import {Card,Empty,ErrorNote,Loading,Page,Status} from '../components/ui';
import {usd} from '../lib/format';
import {capitalCommand,capitalKinds,type CapitalForm,type CapitalKind} from '../lib/equityCapital';
import { ExportButtons } from '../components/ExportButtons';
import { shareholdersReport } from '../lib/reports';
const blankCapital=():CapitalForm=>({kind:'contribution',direction:'increase',amount:'',date:'',reason:''});
export function ShareholdersPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true,qc=useQueryClient();
 const [offset,setOffset]=useState(0),[selected,setSelected]=useState<ShareholderCandidate|null>(null),[reason,setReason]=useState('');
 const q=useQuery({queryKey:['shareholders',offset],queryFn:()=>api.shareholders(offset),enabled:owner,retry:false});
 const [capitalFor,setCapitalFor]=useState<ShareholderCandidate|null>(null),[capital,setCapital]=useState<CapitalForm>(blankCapital()),[recorded,setRecorded]=useState<string|null>(null);
 const today=new Date().toISOString().slice(0,10),parsed=capitalCommand(capital,today);
 const record=useMutation({mutationFn:()=>{if(!capitalFor||!('command' in parsed))throw new Error('Complete the capital entry.');return api.recordEquityCapital(capitalFor.id,parsed.command);},onSuccess:r=>{setRecorded(`Recorded for ${capitalFor?.display_name??capitalFor?.id}. Recorded balance is now ${usd(r.balanceCents)}.`);setCapitalFor(null);setCapital(blankCapital());}});
 const current=q.data?.items.find(x=>x.id===selected?.id);
 const stale=!!selected&&(!current||current.version!==selected.version);
 const valid=!!selected&&!stale&&(selected.shareholder_status==='active'||selected.eligible)&&reason.trim().length>0&&reason.trim().length<=1000;
 const mutation=useMutation({mutationFn:()=>{if(!valid||!selected)throw new Error('Select a current eligible record and provide a reason.');return api.setShareholder(selected.id,selected.version,selected.shareholder_status!=='active',reason.trim());},onSuccess:()=>{setSelected(null);setReason('');},onSettled:async()=>{await qc.invalidateQueries({queryKey:['shareholders']});await qc.invalidateQueries({queryKey:['shareholder-review']});}});
 if(!owner)return <Page title="Shareholders"><Empty>Owner access required.</Empty></Page>;
 const busy=q.isFetching||mutation.isPending||record.isPending;
 return <Page title="Shareholders"><p className="muted">Manage designation only. No funding or profit rights are activated by this action.</p>
 {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<Card title="Eligible accounts and existing designations">
 <ExportButtons report="shareholders" name="Shareholders" build={() => shareholdersReport()} />
 <div className="table-wrap"><table className="table"><thead><tr><th>Name</th><th>Designation</th><th>Eligible</th><th>Version</th><th>Action</th></tr></thead><tbody>{q.data.items.map(x=><tr key={x.id}><td>{x.display_name??x.id}</td><td><Status value={x.shareholder_status}/></td><td>{x.eligible?'Yes':'No'}</td><td>{x.version}</td><td><button className="btn btn-secondary btn-sm" disabled={busy||(!x.eligible&&x.shareholder_status!=='active')} onClick={()=>{setSelected(x);setReason('');setCapitalFor(null);}}>{x.shareholder_status==='active'?'Revoke':'Designate'}</button>{x.shareholder_status==='active'&&<>{' '}<button className="btn btn-secondary btn-sm" disabled={busy} onClick={()=>{setCapitalFor(x);setSelected(null);setCapital(blankCapital());setRecorded(null);record.reset();}}>Record capital</button></>}</td></tr>)}</tbody></table></div>
 <button className="btn btn-secondary" disabled={busy||offset===0} onClick={()=>{setSelected(null);setOffset(Math.max(0,offset-100));}}>Previous</button>{' '}<button className="btn btn-secondary" disabled={busy||!q.data.hasMore} onClick={()=>{setSelected(null);setOffset(offset+100);}}>Next</button>
 </Card>}
 {selected&&<Card title={selected.shareholder_status==='active'?'Confirm revocation':'Confirm designation'}><p>{selected.display_name??selected.id}</p>{stale&&<p role="alert">Record changed. Select its latest version.</p>}<label className="field"><span className="label">Audit reason (required)</span><textarea value={reason} maxLength={1000} disabled={busy} onChange={e=>setReason(e.target.value)}/></label><button className="btn btn-primary" disabled={!valid||busy} onClick={()=>mutation.mutate()}>Confirm</button>{' '}<button className="btn btn-secondary" disabled={mutation.isPending} onClick={()=>setSelected(null)}>Cancel</button></Card>}

 {recorded&&<p role="status">{recorded}</p>}
 {capitalFor&&<Card title="Record capital"><p>{capitalFor.display_name??capitalFor.id}</p><p className="muted">This writes an administrative record that the investor sees read-only. It is not a ledger posting, moves no money and cannot be edited or deleted afterwards. Correct a mistake with an adjustment.</p>
 <label className="field"><span className="label">Entry type</span><select value={capital.kind} disabled={busy} onChange={e=>setCapital({...capital,kind:e.target.value as CapitalKind})}>{capitalKinds.map(k=><option key={k.value} value={k.value}>{k.label}</option>)}</select></label>
 {capital.kind==='adjustment'&&<label className="field"><span className="label">Direction</span><select value={capital.direction} disabled={busy} onChange={e=>setCapital({...capital,direction:e.target.value as CapitalForm['direction']})}><option value="increase">Increase balance</option><option value="decrease">Decrease balance</option></select></label>}
 <label className="field"><span className="label">Amount (USD)</span><input inputMode="decimal" value={capital.amount} disabled={busy} onChange={e=>setCapital({...capital,amount:e.target.value})}/></label>
 <label className="field"><span className="label">Effective date</span><input type="date" max={today} value={capital.date} disabled={busy} onChange={e=>setCapital({...capital,date:e.target.value})}/></label>
 <label className="field"><span className="label">Audit reason (required)</span><textarea value={capital.reason} maxLength={1000} disabled={busy} onChange={e=>setCapital({...capital,reason:e.target.value})}/></label>
 {'command' in parsed?<p>This will record {usd(parsed.command.amountCents)} as {capitalKinds.find(k=>k.value===parsed.command.kind)?.label.toLowerCase()}.</p>:(capital.amount||capital.date||capital.reason)&&<p role="alert">{parsed.error}</p>}
 <button className="btn btn-primary" disabled={!('command' in parsed)||busy} onClick={()=>record.mutate()}>Record</button>{' '}<button className="btn btn-secondary" disabled={record.isPending} onClick={()=>setCapitalFor(null)}>Cancel</button></Card>}
 {mutation.error&&<ErrorNote error={mutation.error}/>}{record.error&&<ErrorNote error={record.error}/>}</Page>;
}
