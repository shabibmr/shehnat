import {useState} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {api,type MasterKind,type MasterRow,type Setting} from '../api/endpoints';
import {Card,ErrorNote,Loading} from './ui';
import {humanize,usd} from '../lib/format';
import {restrictionTypes,validReason,validVersion,validName,validCategory,positiveExposure,settingExposure} from '../lib/masterPolicy';
import { ExportButtons } from './ExportButtons';
import { masterDataReport } from '../lib/reports';

type RestrictionType=typeof restrictionTypes[number];
function Editor({kind}:{kind:MasterKind}){
 const qc=useQueryClient(),[offset,setOffset]=useState(0);
 const q=useQuery({queryKey:['master-data',kind,offset],queryFn:()=>api.masterData(kind,offset),retry:false});
 const countries=useQuery({queryKey:['master-countries'],queryFn:api.countries,enabled:kind==='country-restrictions'});
 const [edit,setEdit]=useState<MasterRow|null>(null),[name,setName]=useState(''),[code,setCode]=useState(''),[parent,setParent]=useState(''),[sort,setSort]=useState('0'),[active,setActive]=useState(true),[country,setCountry]=useState(''),[restriction,setRestriction]=useState<RestrictionType>('all'),[reason,setReason]=useState('');
 const reset=(row:MasterRow|null=null)=>{setEdit(row);setName(row?.name??'');setCode(row?.code??'');setParent(row?.parent_id??'');setSort(String(row?.sort_order??0));setActive(row?.is_active??true);setCountry('');setRestriction('all');setReason('');};
 const category=kind==='product-categories'||kind==='expense-categories',blocked=kind==='country-restrictions';
 const current=edit?q.data?.items.find(r=>r.id===edit.id):undefined;
 const stale=!!edit&&(!current||current.version!==edit.version);
 const valid=validReason(reason)&&(!edit||validVersion(edit.version))&&!stale&&(blocked?(edit? !edit.revoked_at:!!country&&restrictionTypes.some(x=>x===restriction)):category?validCategory(code,name,sort,parent,edit?.id):validName(name,200));
 const mutation=useMutation({mutationFn:async()=>{
  if(!valid)throw new Error('Check the current version and required fields.');
  if(blocked)return edit?api.revokeCountry(edit.id,edit.version,reason.trim()):api.blockCountry({countryId:country,restrictionType:restriction,reason:reason.trim()});
  const body={...(edit?{id:edit.id,version:edit.version}:{}),name:name.trim(),active,reason:reason.trim()};
  return category?api.saveCategory({...body,code,sortOrder:Number(sort),...(parent?{parentId:parent}:{})},kind):api.saveGoods(body);
 },onSuccess:()=>reset(),onSettled:async()=>{await qc.invalidateQueries({queryKey:['master-data',kind]});await qc.invalidateQueries({queryKey:['categories']});}});
 const busy=q.isFetching||mutation.isPending;
 return <Card title={humanize(kind)}>
  {q.isPending?<Loading/>:q.error?<ErrorNote error={q.error}/>:<>
   <ExportButtons report={kind} name={humanize(kind)} build={() => masterDataReport(kind)} />
   <div className="table-wrap"><table className="table"><thead><tr><th scope="col">Item</th><th scope="col">Status</th><th scope="col">Version</th><th scope="col">Action</th></tr></thead><tbody>
   {q.data.items.map(row=><tr key={row.id}><td>{blocked?(countries.data?.items.find(c=>c.id===row.country_id)?.name??row.country_id)+' · '+humanize(row.restriction_type):row.name}{category&&<div className="muted">{row.code}</div>}</td><td>{blocked?(row.revoked_at?'Revoked':'Not revoked'):row.is_active?'Active':'Inactive'}</td><td>{row.version}</td><td>{(!blocked||!row.revoked_at)&&<button type="button" className="btn btn-secondary btn-sm" disabled={busy} onClick={()=>reset(row)}>{blocked?'Revoke':'Edit'}</button>}</td></tr>)}
   </tbody></table></div>
   <button className="btn btn-secondary btn-sm" disabled={busy||offset===0} onClick={()=>{reset();setOffset(Math.max(0,offset-100));}}>Previous</button>{' '}
   <button className="btn btn-secondary btn-sm" disabled={busy||!q.data.hasMore} onClick={()=>{reset();setOffset(offset+100);}}>Next</button>
   <form onSubmit={e=>{e.preventDefault();if(valid&&!busy)mutation.mutate();}}>
    <h3>{edit?(blocked?'Revoke restriction':'Edit item'):'Add item'}</h3>
    {stale&&<p role="alert">The record changed. Cancel and select its latest version before saving.</p>}
    <fieldset disabled={busy}>
    {blocked?(edit?<p>Revoke {humanize(edit.restriction_type)} restriction for {countries.data?.items.find(c=>c.id===edit.country_id)?.name??edit.country_id}?</p>:<>
    <label className="field"><span className="label">Country</span><select value={country} onChange={e=>setCountry(e.target.value)}><option value="">Select country</option>{countries.data?.items.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
    {countries.error&&<ErrorNote error={countries.error}/>}
    <label className="field"><span className="label">Restriction scope</span><select value={restriction} onChange={e=>{const value=restrictionTypes.find(t=>t===e.target.value);if(value)setRestriction(value)}}>{restrictionTypes.map(t=><option key={t} value={t}>{humanize(t)}</option>)}</select></label></>):<>
    <label className="field"><span className="label">Name</span><input value={name} maxLength={category?100:200} onChange={e=>setName(e.target.value)}/></label>
    {category&&<><label className="field"><span className="label">Code (immutable after creation)</span><input value={code} disabled={!!edit} maxLength={30} onChange={e=>setCode(e.target.value)}/></label>
    <label className="field"><span className="label">Parent category</span><select value={parent} onChange={e=>setParent(e.target.value)}><option value="">None</option>{parent&&!q.data.items.some(r=>r.id===parent&&r.is_active)&&<option value={parent}>{parent} (existing parent)</option>}{q.data.items.filter(r=>r.id!==edit?.id&&r.is_active).map(r=><option key={r.id} value={r.id}>{r.name}</option>)}</select></label>
    <label className="field"><span className="label">Sort order</span><input inputMode="numeric" value={sort} onChange={e=>setSort(e.target.value)}/></label></>}
    <label className="checkbox"><input type="checkbox" checked={active} onChange={e=>setActive(e.target.checked)}/>Active</label></>}
    <label className="field"><span className="label">Audit reason (required)</span><textarea value={reason} maxLength={1000} onChange={e=>setReason(e.target.value)}/></label>
    <button className="btn btn-primary" disabled={!valid||busy} type="submit">{blocked&&edit?'Confirm revoke':'Save'}</button>{' '}
    <button className="btn btn-secondary" type="button" onClick={()=>reset()}>Clear / cancel</button>
    </fieldset>
   </form>
  </>}{mutation.error&&<ErrorNote error={mutation.error}/>}
 </Card>;
}
export function ExposureEditor({setting}:{setting:Setting|undefined}){
 const qc=useQueryClient(),[value,setValue]=useState(''),[reason,setReason]=useState(''),[version,setVersion]=useState<number|null>(null);
 const stale=version!==null&&version!==setting?.version;
 const cents=positiveExposure(value);
 const mutation=useMutation({mutationFn:()=>{if(!cents||!validReason(reason)||!validVersion(version)||stale)throw new Error('Review the current setting and enter a reason.');return api.saveDefaultExposure(version!,cents,reason.trim());},onSuccess:()=>{setValue('');setReason('');setVersion(null);},onSettled:()=>qc.invalidateQueries({queryKey:['settings']})});
 return <Card title="Default Deal Broker exposure"><p>Current: {usd(settingExposure(setting?.value))} · Version {setting?.version??'Unavailable'}</p>
 {stale&&<p role="alert">Setting changed. Start editing again.</p>}
 <button type="button" className="btn btn-secondary" disabled={!validVersion(setting?.version)||mutation.isPending} onClick={()=>{setVersion(setting!.version);setValue('');setReason('');}}>Edit current version</button>
 {version!==null&&<form onSubmit={e=>{e.preventDefault();if(cents&&validReason(reason)&&!stale&&!mutation.isPending)mutation.mutate();}}>
 <label className="field"><span className="label">New exposure (USD)</span><input inputMode="decimal" value={value} onChange={e=>setValue(e.target.value)} disabled={mutation.isPending}/></label>
 <label className="field"><span className="label">Audit reason (required)</span><textarea value={reason} maxLength={1000} onChange={e=>setReason(e.target.value)} disabled={mutation.isPending}/></label>
 <button type="submit" className="btn btn-primary" disabled={!cents||!validReason(reason)||stale||mutation.isPending}>Save exposure</button>
 </form>}{mutation.error&&<ErrorNote error={mutation.error}/>}</Card>;
}
export function MasterDataEditor(){return <><Editor kind="country-restrictions"/><Editor kind="prohibited-goods"/><Editor kind="product-categories"/><Editor kind="expense-categories"/></>;}
