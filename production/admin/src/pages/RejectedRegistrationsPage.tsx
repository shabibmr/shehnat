import {useMe} from '../auth/auth';
import {useState} from 'react';
import {useQuery,useMutation,useQueryClient} from '@tanstack/react-query';
import {api,subjectLabel,type RejectedRegistration} from '../api/endpoints';
import {Page,Card,Status,Loading,ErrorNote,Empty} from '../components/ui';
import { ExportButtons } from '../components/ExportButtons';
import { rejectedRegistrationsReport } from '../lib/reports';
function ReopenRow({item}:{item:RejectedRegistration}){
 const [reason,setReason]=useState('');
 const qc=useQueryClient();
 const mutation=useMutation({mutationFn:()=>api.reopenRegistration(item.id,item.version,reason.trim()),onSuccess:async()=>{await qc.invalidateQueries({queryKey:['rejected-registrations']});await qc.invalidateQueries({queryKey:['approvals']})}});
 return <Card title={item.display_name??'Unnamed applicant'}>
 <p>{subjectLabel(item.application_type)} · Revision {item.current_revision} · <Status value={item.status}/></p>
 <p>{item.decision_reason??'No recorded reason'}</p>
 <form onSubmit={e=>{e.preventDefault();if(reason.trim()&&reason.trim().length<=1000&&!mutation.isPending)mutation.mutate()}}>
 <label className="field"><span className="label">Reason for exceptional reopening (required)</span><textarea value={reason} maxLength={1000} onChange={e=>setReason(e.target.value)}/></label>
 <p className="muted">Reopening returns the registration to the applicant for correction. It does not approve it.</p>
 {mutation.error&&<ErrorNote error={mutation.error}/>}
 <button className="btn btn-primary" disabled={!reason.trim()||mutation.isPending} type="submit">Reopen for correction</button>
 </form></Card>;
}
export function RejectedRegistrationsPage(){
 const allowed=useMe().canReopenRegistrations===true;
 const q=useQuery({queryKey:['rejected-registrations'],queryFn:api.rejectedRegistrations,retry:false,enabled:allowed});
 if(!allowed)return <Page title="Rejected registrations"><Empty>Owner access required.</Empty></Page>;
 return <Page title="Rejected registrations" actions={<ExportButtons report="rejected-registrations" name="Rejected registrations" build={() => rejectedRegistrationsReport()} />}>{q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:q.data.items.length?q.data.items.map(item=><ReopenRow key={item.id} item={item}/>):<Empty>No rejected registrations.</Empty>}</Page>;
}
