import {useState,type ReactNode} from 'react';
import {useMutation,useQuery,useQueryClient} from '@tanstack/react-query';
import {Link,Navigate,NavLink,useParams} from 'react-router';
import {brokerApplications,brokerBankAccounts,brokerDocument,brokerDocuments,brokerProfile,brokerStatusHistory,changeBrokerStatus,changeExposure,exposureHistory,sameProfileSnapshot,type BrokerDocument,type BrokerProfile} from '../api/dealBrokers';
import {ApiError} from '../api/client';
import {useCountryName} from '../api/reference';
import {useMe} from '../auth/auth';
import {EvidencePreview} from '../components/EvidencePreview';
import {Page,Card,Empty,Loading,ErrorNote,Status} from '../components/ui';
import {bytes,dateTime,humanize,usd,usdToCents} from '../lib/format';
import {createReviewCommandLock} from '../lib/reviewCommandLock';
import {OpportunityList,ShipmentList} from './DealListPages';
import '../styles/deal-brokers.css';
import {ExportButtons} from '../components/ExportButtons';
import {exposureHistoryReport} from '../lib/reports';

const tabs={overview:'Overview',listings:'Listings',shipments:'Shipments',documents:'Documents',bank:'Bank accounts',history:'History'} as const;
type Tab=keyof typeof tabs;
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const blockerText:Record<string,string>={
 open_listings:'Has listings in review, awaiting terms, approved or live.',
 active_shareholder:'Is an active shareholder.',
 party_not_active:'The party record is not active.',
 kyc_not_approved:'Identity KYC is not approved.',
 country_restricted:'The registration or residence country is restricted.',
 no_exposure_limit:'No exposure limit is set.',
 user_not_active:'The sign-in account is not active.',
 active_restriction:'A listing block or account suspension is in force.',
};

function Fields({rows}:{rows:[string,ReactNode][]}){
 return <dl className="details">{rows.map(([label,value])=><div className="details-row" key={label}><dt>{label}</dt><dd>{value===null||value===''?'—':<bdi>{value}</bdi>}</dd></div>)}</dl>;
}

interface PageOf<T>{items:T[];nextCursor:string|null}
// One cursor-paged section with its own loading, retry and empty states.
function Paged<T>({name,partyId,load,empty,children}:{name:string;partyId:string;load:(cursor:string|null)=>Promise<PageOf<T>>;empty:string;children:(items:T[])=>ReactNode}){
 const me=useMe();
 const [cursors,setCursors]=useState<(string|null)[]>([null]);
 const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:[name,me.id,partyId,cursor],queryFn:()=>load(cursor),retry:false,gcTime:0});
 if(q.isPending)return <Loading/>;
 if(q.error)return <><ErrorNote error={q.error}/><button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Try again</button></>;
 return <>
  {q.data.items.length?children(q.data.items):<Empty>{empty}</Empty>}
  {(cursors.length>1||q.data.nextCursor)&&<div className="broker-actions">
   <button type="button" className="btn btn-secondary btn-sm" disabled={q.isFetching||cursors.length===1} onClick={()=>setCursors(c=>c.slice(0,-1))}>Previous</button>
   <button type="button" className="btn btn-secondary btn-sm" disabled={q.isFetching||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setCursors(c=>[...c,next]);}}>Next</button>
  </div>}
 </>;
}

function Table({head,children}:{head:string[];children:ReactNode}){
 return <div className="table-wrap"><table className="table"><thead><tr>{head.map(h=><th scope="col" key={h}>{h}</th>)}</tr></thead><tbody>{children}</tbody></table></div>;
}

export function Blockers({codes}:{codes:string[]}){
 return <ul className="broker-blockers">{(codes.length?codes.map(c=>blockerText[c]??humanize(c)):['The approval record is incomplete.']).map(text=><li key={text}>{text}</li>)}</ul>;
}

function Actions({profile,refreshing}:{profile:BrokerProfile;refreshing:boolean}){
 const me=useMe(),qc=useQueryClient();
 const [form,setForm]=useState<{mode:'exposure'|'status';reviewed:BrokerProfile}|null>(null);
 const [amount,setAmount]=useState(''),[reason,setReason]=useState('');
 const [pending,setPending]=useState(false);
 const [lock]=useState(()=>createReviewCommandLock(setPending));
 const cents=usdToCents(amount);
 const stale=!!form&&!sameProfileSnapshot(form.reviewed,profile);
 const amountOk=!!form&&!!cents&&cents!=='0'&&cents.length<=18&&cents!==form.reviewed.exposure.limitCents;
 const valid=!!form&&!stale&&!refreshing&&reason.trim().length>0&&reason.trim().length<=1000&&(form.mode==='status'||amountOk);
 const change=useMutation({retry:false,mutationFn:()=>lock.run(async():Promise<void>=>{
  if(!form||!valid)throw new ApiError(409,'stale_version');
  const {reviewed}=form,versions={id:reviewed.partyId,profileVersion:reviewed.profileVersion,roleVersion:reviewed.roleVersion};
  try{
   if(form.mode==='status')await changeBrokerStatus(versions,reviewed.roleStatus==='active'?'suspended':'active',reason.trim());
   else await changeExposure(versions,cents!,reason.trim());
  }finally{
   // Success or not, what is on screen must be what the server now holds.
   await Promise.all(['broker-profile','broker-exposure-history','broker-status-history','deal-brokers'].map(name=>qc.invalidateQueries({queryKey:[name,me.id]})));
  }
 }),onSuccess:()=>{setForm(null);setAmount('');setReason('');}});
 const open=(mode:'exposure'|'status')=>{change.reset();setAmount('');setReason('');setForm({mode,reviewed:profile});};
 const {roleStatus,actions}=profile;
 if(roleStatus!=='active'&&roleStatus!=='suspended')return <p className="muted">No actions are available while the role is {humanize(roleStatus).toLowerCase()}.</p>;
 const suspending=roleStatus==='active',allowed=suspending?actions.canSuspend:actions.canReactivate;
 const busy=pending||change.isPending;
 return <>
  <div className="broker-actions">
   <button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>open('exposure')}>Amend exposure</button>
   <button type="button" className="btn btn-secondary" disabled={busy||!allowed} onClick={()=>open('status')}>{suspending?'Suspend':'Reactivate'}</button>
  </div>
  {!allowed&&<div className="muted">{suspending?'Suspend':'Reactivate'} is unavailable:<Blockers codes={suspending?actions.suspendBlockers:actions.reactivateBlockers}/></div>}
  {change.error&&<ErrorNote error={change.error}/>}
  {form&&<Card title={form.mode==='exposure'?'Confirm exposure amendment':form.reviewed.roleStatus==='active'?'Confirm suspension':'Confirm reactivation'}>
   {stale&&<div role="alert" className="status status-warning"><span className="status-word">Record changed</span> Review the latest record before confirming. <button type="button" className="btn btn-secondary btn-sm" onClick={()=>open(form.mode)}>Use latest record</button></div>}
   {form.mode==='exposure'?<>
    <p>Current limit <bdi>{usd(form.reviewed.exposure.limitCents)}</bdi> · used <bdi>{usd(form.reviewed.exposure.usedCents)}</bdi>. No money moves and existing listing terms do not change.</p>
    <label className="field"><span className="label">New exposure limit (USD)</span><input inputMode="decimal" value={amount} disabled={busy} onChange={e=>setAmount(e.target.value)}/></label>
    {cents&&<p>Proposed limit: <bdi>{usd(cents)}</bdi></p>}
    {cents&&BigInt(cents)<BigInt(form.reviewed.exposure.usedCents)&&<p role="alert" className="status status-warning">This limit is below the exposure already used. Existing listings stay; further approvals are blocked.</p>}
   </>:<p>Proposed status: {form.reviewed.roleStatus==='active'?'Suspended':'Active'}. No money moves; existing commitments are not transferred or cancelled.</p>}
   <label className="field"><span className="label">Audit reason (required)</span><textarea maxLength={1000} value={reason} disabled={busy} onChange={e=>setReason(e.target.value)}/></label>
   <div className="broker-actions">
    <button type="button" className="btn btn-primary" disabled={!valid||busy} onClick={()=>change.mutate()}>{busy?'Saving…':'Confirm change'}</button>
    <button type="button" className="btn btn-secondary" disabled={busy} onClick={()=>setForm(null)}>Cancel</button>
   </div>
  </Card>}
 </>;
}

function Overview({profile}:{profile:BrokerProfile}){
 const country=useCountryName(),{trading,party,exposure}=profile;
 const counts=Object.entries(profile.listingCounts);
 return <>
  <Card title="Trading"><Fields rows={[
   ['Trading name',trading.name],['Registration country',country(trading.registrationCountryId)],
   ['Registration number',trading.registrationNumber??'None (individual trader)'],['Activities',trading.activities],
   ['Years of experience',trading.yearsOfExperience],['Previous shipments (declared)',trading.previousShipmentCount],['Approved on',dateTime(trading.approvedAt)],
  ]}/></Card>
  {party.idExpired&&<p role="alert" className="error-text">The approved ID expired on {party.idExpiryDate}. {party.idBlocksListings?'New listings are blocked until a renewal is approved.':'New listings are not blocked yet: ID renewal is not switched on.'}</p>}
  <Card title="Person"><Fields rows={[
   ['Party number',party.partyNumber],['Name',party.displayName],['Email',party.email],['Account status',humanize(party.userStatus)],
   ['Nationality',country(party.nationalityId)],['Residence',country(party.residenceCountryId)],
   ['KYC verified on',dateTime(party.kycVerifiedAt)],['ID valid until',party.idExpiryDate??'Not recorded'],['Registered on',dateTime(party.createdAt)],
  ]}/></Card>
  <Card title="Exposure"><Fields rows={[['Limit',usd(exposure.limitCents)],['Used',usd(exposure.usedCents)],['Available',usd(exposure.availableCents)]]}/></Card>
  <Card title="Listings by status">{counts.length?<Fields rows={counts.map(([status,n])=>[humanize(status),n])}/>:<Empty>No listings yet.</Empty>}</Card>
 </>;
}

async function download(partyId:string,file:BrokerDocument){
 const url=URL.createObjectURL(await brokerDocument(partyId,file.versionId));
 const link=document.createElement('a');link.href=url;link.download=file.fileName;link.click();
 setTimeout(()=>URL.revokeObjectURL(url),60_000);
}

function Documents({partyId}:{partyId:string}){
 const [error,setError]=useState<unknown>(null);
 return <Card title="Application documents">
  <p className="muted">Files sent with this broker's applications. Listing and shipment files are on their own records. Opening a file is recorded.</p>
  {error!==null&&<ErrorNote error={error}/>}
  <Paged name="broker-documents" partyId={partyId} load={c=>brokerDocuments(partyId,c)} empty="No application documents.">{items=><ul className="list">
   {items.map(file=><li key={file.versionId} className="broker-document">
    <div className="broker-wrap"><strong>{humanize(file.documentType)}</strong> · <bdi>{file.fileName}</bdi> <Status value={file.scanStatus}/></div>
    <div className="muted"><bdi>{file.applicationNumber}</bdi> revision {file.revision} · {bytes(file.sizeBytes)} · uploaded by {file.uploadedBy} on {dateTime(file.uploadedAt)}</div>
    {file.scanStatus==='clean'?<EvidencePreview load={()=>brokerDocument(partyId,file.versionId)} mime={file.mimeType} label={file.fileName}>
     <button type="button" className="btn btn-secondary btn-sm" aria-label={`Download ${file.fileName}`} onClick={()=>{setError(null);download(partyId,file).catch(setError);}}>Download</button>
    </EvidencePreview>:<p className="muted">Available only after a clean scan.</p>}
   </li>)}
  </ul>}</Paged>
 </Card>;
}

function Bank({partyId}:{partyId:string}){
 const country=useCountryName();
 return <Card title="Bank accounts">
  <p className="muted">Account numbers are masked. Verify accounts on <Link to="/bank-accounts">Bank accounts</Link>.</p>
  <Paged name="broker-bank-accounts" partyId={partyId} load={c=>brokerBankAccounts(partyId,c)} empty="No bank accounts.">{items=><Table head={['Bank','Country','Account holder','Last four','Verification','Default','Active','Submitted on']}>
   {items.map(a=><tr key={a.id}><td className="broker-wrap"><bdi>{a.bankName}</bdi></td><td>{country(a.bankCountryId)}</td><td className="broker-wrap"><bdi>{a.accountHolderName}</bdi></td><td><bdi>{a.lastFour??'—'}</bdi></td><td><Status value={a.status}/></td><td>{a.isDefault?'Yes':'No'}</td><td>{a.isActive?'Yes':'No'}</td><td>{dateTime(a.submittedAt)}</td></tr>)}
  </Table>}</Paged>
 </Card>;
}

// Only an application still waiting for a decision has a review page to open.
function reviewPath(type:string,status:string,id:string){
 if(status!=='submitted'&&status!=='under_review')return null;
 return type==='manager_registration'?`/deal-broker-registrations/${id}`:type==='identity_kyc'||type==='kyc_renewal'?`/kyc/${id}`:null;
}

function History({partyId,name}:{partyId:string;name:string}){
 return <>
  <Card title="Applications"><Paged name="broker-applications" partyId={partyId} load={c=>brokerApplications(partyId,c)} empty="No applications.">{items=><Table head={['Number','Type','Status','Revision','Submitted','Decided','Decision reason']}>
   {items.map(a=>{const path=reviewPath(a.applicationType,a.status,a.id);return <tr key={a.id}><td>{path?<Link to={path}><bdi>{a.applicationNumber}</bdi></Link>:<bdi>{a.applicationNumber}</bdi>}</td><td>{humanize(a.applicationType)}</td><td><Status value={a.status}/></td><td>{a.revision}</td><td>{dateTime(a.submittedAt)}</td><td>{dateTime(a.decidedAt)}</td><td className="broker-wrap">{a.decisionReason??'—'}</td></tr>;})}
  </Table>}</Paged></Card>
  <Card title="Exposure history">
   <ExportButtons report="exposure-history" name="Exposure history" entityId={partyId} build={()=>exposureHistoryReport(partyId,name)}/>
   <p className="muted">Recorded initial approvals and exposure amendments. Older approvals may not record a source or reason; missing information is not inferred.</p>
   <Paged name="broker-exposure-history" partyId={partyId} load={c=>exposureHistory(partyId,c)} empty="No recorded exposure history.">{items=><Table head={['Recorded','Event','Previous limit','New limit','Profile version','Reason','Actor']}>
    {items.map(r=><tr key={r.id}><td>{dateTime(r.createdAt)}</td><td>{r.kind==='amendment'?'Amendment':r.source==='default'?'Initial approval · Default':r.source==='owner_override'?'Initial approval · Owner override':'Initial approval'}</td><td><bdi>{usd(r.previous)}</bdi></td><td><bdi>{usd(r.next)}</bdi></td><td>{r.profileVersion??'—'}</td><td className="broker-wrap">{r.reason??'—'}</td><td className="broker-wrap"><bdi>{r.actorId}</bdi></td></tr>)}
   </Table>}</Paged>
  </Card>
  <Card title="Status changes"><Paged name="broker-status-history" partyId={partyId} load={c=>brokerStatusHistory(partyId,c)} empty="No status changes recorded.">{items=><Table head={['Time','From','To','Reason','Actor']}>
   {items.map(r=><tr key={r.id}><td>{dateTime(r.createdAt)}</td><td>{humanize(r.from)}</td><td>{humanize(r.to)}</td><td className="broker-wrap">{r.reason??'—'}</td><td className="broker-wrap"><bdi>{r.actorName??r.actorId??'—'}</bdi></td></tr>)}
  </Table>}</Paged></Card>
 </>;
}

const back=<p><Link to="/deal-brokers">All Deal Brokers</Link></p>;
function NotFound(){return <Page title="Deal Broker not found">{back}</Page>;}

export function BrokerProfilePage(){
 const {partyId='',tab}=useParams();
 const me=useMe(),owner=me.canReopenRegistrations===true;
 const known=uuid.test(partyId),current=tab!==undefined&&Object.hasOwn(tabs,tab)?tab as Tab:null;
 // Each successful read is written to the audit log, so read only when asked to.
 const q=useQuery({queryKey:['broker-profile',me.id,partyId],queryFn:()=>brokerProfile(partyId),enabled:owner&&known&&current!==null,retry:false,gcTime:0,staleTime:Infinity,refetchOnWindowFocus:false,refetchOnReconnect:false});
 if(!owner)return <Page title="Deal Broker"><Empty>Owner access required.</Empty></Page>;
 if(!known||(q.error instanceof ApiError&&q.error.status===404))return <NotFound/>;
 if(current===null)return <Navigate to={`/deal-brokers/${partyId}/overview`} replace/>;
 if(!q.data)return <Page title="Deal Broker">{back}{q.error?<><ErrorNote error={q.error}/><button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Try again</button></>:<Loading/>}</Page>;
 const profile=q.data;
 return <Page key={profile.partyId} title={profile.trading.name??profile.party.displayName} actions={<button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh</button>}>
  {back}
  <p className="broker-summary"><bdi>{profile.party.partyNumber}</bdi><span>Role <Status value={profile.roleStatus}/></span><span>KYC <Status value={profile.kycStatus}/></span></p>
  {profile.restrictions.map(r=><div key={`${r.type}:${r.effectiveFrom}`} className="status status-warning"><span className="status-word">Restriction</span> {humanize(r.type)}: {r.reason} · from {dateTime(r.effectiveFrom)}{r.effectiveTo?` until ${dateTime(r.effectiveTo)}`:''}</div>)}
  {q.error&&<ErrorNote error={q.error}/>}
  <Actions profile={profile} refreshing={q.isFetching}/>
  <nav className="broker-tabs" aria-label="Deal Broker sections">{Object.entries(tabs).map(([key,label])=><NavLink key={key} to={`/deal-brokers/${profile.partyId}/${key}`}>{label}</NavLink>)}</nav>
  {current==='overview'&&<Overview profile={profile}/>}
  {current==='listings'&&<Card><OpportunityList filters={{broker:profile.party.partyNumber}}/></Card>}
  {current==='shipments'&&<Card><ShipmentList filters={{broker:profile.party.partyNumber}}/></Card>}
  {current==='documents'&&<Documents partyId={profile.partyId}/>}
  {current==='bank'&&<Bank partyId={profile.partyId}/>}
  {current==='history'&&<History partyId={profile.partyId} name={profile.trading.name??profile.party.displayName}/>}
 </Page>;
}
