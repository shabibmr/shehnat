import {useEffect,useState,type ReactNode} from 'react';
import {useQuery} from '@tanstack/react-query';
import {Link,useSearchParams} from 'react-router';
import {deals,type DealShipment} from '../api/deals';
import {api} from '../api/endpoints';
import {useCategoryName,useCountryName} from '../api/reference';
import {PagedList} from '../components/PagedList';
import {Card,Page,Status} from '../components/ui';
import {dateTime,humanize,usd} from '../lib/format';
import '../styles/deals.css';

const listingStatuses=['in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'];
const stages=['Funding open','Goods purchased','Loaded at port','At sea','Customs cleared','Goods sold','Profit paid out'];
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const empty='Nothing matches here yet.';
/** The server refuses a one-letter search. */
export const textFilter=(input:string)=>{const value=input.trim();return value.length>=2?value:'';};

// Selected values live in the address bar; typed names do not.
function useFilters(){
 const [params,setParams]=useSearchParams();
 const [typed,setTyped]=useState({broker:'',q:''}),[applied,setApplied]=useState({broker:'',q:''});
 useEffect(()=>{const timer=setTimeout(()=>setApplied({broker:textFilter(typed.broker),q:textFilter(typed.q)}),300);return ()=>clearTimeout(timer);},[typed]);
 return {
  applied,typed,
  type:(name:'broker'|'q',value:string)=>setTyped(current=>({...current,[name]:value})),
  pick:(name:string,ok:(v:string)=>boolean)=>{const v=params.get(name)??'';return ok(v)?v:'';},
  choose:(name:string,value:string)=>setParams(current=>{const next=new URLSearchParams(current);if(value)next.set(name,value);else next.delete(name);return next;},{replace:true}),
  dirty:!!(typed.broker||typed.q||[...params].length),
  clear:()=>{setTyped({broker:'',q:''});setApplied({broker:'',q:''});setParams({},{replace:true});},
 };
}
function Filters({state,search,children}:{state:ReturnType<typeof useFilters>;search?:string;children:ReactNode}){
 return <form className="inline-form deal-filters" role="search" onSubmit={e=>e.preventDefault()}>
  {search&&<label className="field field-grow"><span className="label">{search}</span><input type="search" maxLength={100} autoComplete="off" value={state.typed.q} onChange={e=>state.type('q',e.target.value)}/></label>}
  <label className="field field-grow"><span className="label">Deal Broker name or party number</span><input type="search" maxLength={100} autoComplete="off" value={state.typed.broker} onChange={e=>state.type('broker',e.target.value)}/></label>
  {children}
  <button type="button" className="btn btn-secondary" disabled={!state.dirty} onClick={state.clear}>Clear filters</button>
 </form>;
}
function Select({label,value,onChange,options}:{label:string;value:string;onChange:(v:string)=>void;options:[string,string][]}){
 return <label className="field"><span className="label">{label}</span><select value={value} onChange={e=>onChange(e.target.value)}><option value="">All</option>{options.map(([key,text])=><option key={key} value={key}>{text}</option>)}</select></label>;
}
function Listing({to,number,name}:{to:string;number:string;name:string}){
 return <><td><Link to={to}><bdi>{number}</bdi></Link></td><td className="deal-name"><bdi>{name}</bdi></td></>;
}
const Money=({cents}:{cents:string})=><td className="num"><bdi>{usd(cents)}</bdi></td>;

export function OpportunityList({filters}:{filters:Record<string,string>}){
 const country=useCountryName(),category=useCategoryName();
 return <PagedList name="staff-opportunities" filters={filters} load={cursor=>deals.opportunities(cursor,filters)} empty={empty}
   head={['Listing','Name','Deal Broker','Status','Category','Route','Funding target','Expected sale','Cycle','Submitted']}
   row={r=><><Listing to={`/listings/${r.id}`} number={r.listingNumber} name={r.name}/><td className="deal-name"><bdi>{r.brokerName}</bdi></td><td><Status value={r.status}/></td>
    <td>{category(r.categoryId)}</td><td>{country(r.originCountryId)} → {country(r.destinationCountryId)}</td><Money cents={r.fundingTargetCents}/><Money cents={r.expectedSaleCents}/>
    <td className="num">{r.cycleDays} days</td><td>{dateTime(r.submittedAt)}</td></>}/>;
}
export function OpportunitiesPage(){
 const state=useFilters();
 const countries=useQuery({queryKey:['meta','countries'],queryFn:api.countries,staleTime:3600000});
 const categories=useQuery({queryKey:['meta','categories'],queryFn:api.categories,staleTime:3600000});
 const filters={...state.applied,status:state.pick('status',v=>listingStatuses.includes(v)),categoryId:state.pick('categoryId',v=>uuid.test(v)),
  originCountryId:state.pick('originCountryId',v=>uuid.test(v)),destinationCountryId:state.pick('destinationCountryId',v=>uuid.test(v))};
 const countryOptions=(countries.data?.items??[]).map(c=>[c.id,c.name] as [string,string]);
 return <Page title="All opportunities">
  <Filters state={state} search="Listing name or number">
   <Select label="Status" value={filters.status} onChange={v=>state.choose('status',v)} options={listingStatuses.map(v=>[v,humanize(v)])}/>
   <Select label="Category" value={filters.categoryId} onChange={v=>state.choose('categoryId',v)} options={(categories.data?.items??[]).map(c=>[c.id,c.name])}/>
   <Select label="Origin" value={filters.originCountryId} onChange={v=>state.choose('originCountryId',v)} options={countryOptions}/>
   <Select label="Destination" value={filters.destinationCountryId} onChange={v=>state.choose('destinationCountryId',v)} options={countryOptions}/>
  </Filters>
  <Card><OpportunityList filters={filters}/></Card>
 </Page>;
}

export function ActiveDealsPage(){
 const state=useFilters(),filters={broker:state.applied.broker,funding:state.pick('funding',v=>v==='full'||v==='partial')};
 return <Page title="Funding progress">
  <Filters state={state}><Select label="Funding" value={filters.funding} onChange={v=>state.choose('funding',v)} options={[['full','Fully funded'],['partial','Not fully funded']]}/></Filters>
  <Card><PagedList name="staff-active-deals" filters={filters} load={cursor=>deals.active(cursor,filters)} empty={empty}
   head={['Listing','Name','Deal Broker','Status','Percent funded','Target','Funded','Remaining','From Broker','From investors','From Treasury','Live since']}
   row={r=><><Listing to={`/listings/${r.id}`} number={r.listingNumber} name={r.name}/><td className="deal-name"><bdi>{r.brokerName}</bdi></td><td><Status value={r.status}/></td>
    <td className="num">{r.fundedPercent}%</td>{[r.targetCents,r.fundedCents,r.remainingCents,r.brokerCents,r.investorCents,r.treasuryCents].map((v,i)=><Money key={i} cents={v}/>)}
    <td>{dateTime(r.liveAt)}</td></>}/></Card>
 </Page>;
}

export function pendingActions(r:Pick<DealShipment,'awaitingVerification'|'expensesAwaiting'|'changesAwaiting'>):string{
 const count=(n:number,one:string,many:string)=>n?[`${n} ${n===1?one:many}`]:[];
 return [...count(r.awaitingVerification,'step to verify','steps to verify'),...count(r.expensesAwaiting,'expense to decide','expenses to decide'),...count(r.changesAwaiting,'plan change open','plan changes open')].join(', ')||'None';
}
export function ShipmentList({filters}:{filters:Record<string,string>}){
 const country=useCountryName();
 return <PagedList name="staff-shipments" filters={filters} load={cursor=>deals.shipments(cursor,filters)} empty="No fully funded opportunity matches here."
   head={['Listing','Shipment','Stage','Deal Broker','Route','Current step','Planned','Timing','Waiting on staff']}
   row={r=><><Listing to={`/shipments/${r.listingId}`} number={r.listingNumber} name={r.shipmentName}/><td>{r.opened?r.stageName??stages[r.stageNo]:'Not opened'}</td><td className="deal-name"><bdi>{r.brokerName}</bdi></td>
    <td>{country(r.originCountryId)} → {country(r.destinationCountryId)}</td>
    <td>{r.currentStep?<bdi>{r.currentStep}</bdi>:'—'}</td><td>{dateTime(r.plannedAt)}</td><td>{r.late?<Status value="late"/>:r.plannedAt?'On time':'—'}</td><td>{pendingActions(r)}</td></>}/>;
}
export function ShipmentsPage(){
 const state=useFilters();
 const filters={broker:state.applied.broker,status:state.pick('status',v=>v==='live'||v==='completed'),stage:state.pick('stage',v=>/^[0-6]$/.test(v)),lateOnly:state.pick('lateOnly',v=>v==='true')};
 return <Page title="Shipments">
  <Filters state={state}>
   <Select label="Status" value={filters.status} onChange={v=>state.choose('status',v)} options={[['live','In progress'],['completed','Paid out']]}/>
   <Select label="Stage" value={filters.stage} onChange={v=>state.choose('stage',v)} options={stages.map((name,i)=>[String(i),name])}/>
   <Select label="Timing" value={filters.lateOnly} onChange={v=>state.choose('lateOnly',v)} options={[['true','Late only']]}/>
  </Filters>
  <Card><ShipmentList filters={filters}/></Card>
 </Page>;
}
