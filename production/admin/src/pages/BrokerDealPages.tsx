import {useEffect,useState,type ReactNode} from 'react';
import {useQuery} from '@tanstack/react-query';
import {Link,useSearchParams} from 'react-router';
import {activeDeals,currentShipments,opportunities,type CurrentShipment,type DealFilters,type OpportunityFilters,type ShipmentFilters} from '../api/brokerDeals';
import {api} from '../api/endpoints';
import {useCategoryName,useCountryName} from '../api/reference';
import {useMe} from '../auth/auth';
import {Page,Card,Empty,Loading,ErrorNote,Status} from '../components/ui';
import {usd,dateTime,humanize} from '../lib/format';
import '../styles/deal-brokers.css';

const listingStatuses=['in_review','returned','rejected','awaiting_terms','approved','live','withdrawn','cancelled','completed'];
export const stages=['Funding open','Goods purchased','Loaded at port','At sea','Customs cleared','Goods sold','Profit paid out'];
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
// A broker name stays out of the address bar; only known values are read from it.
export const textFilter=(input:string)=>{const value=input.trim();return value.length>=2?value:'';};

interface Loaded<T>{items:T[];nextCursor:string|null}
function PagedList<T extends {id:string}>({name,filters,load,filtered,empty,noMatch,head,row}:{name:string;filters:object;load:(cursor:string|null)=>Promise<Loaded<T>>;
 filtered:boolean;empty:string;noMatch:string;head:string[];row:(item:T)=>ReactNode}){
 const me=useMe();
 // Any filter change starts again from the first page.
 const filterKey=JSON.stringify(filters);
 const [paging,setPaging]=useState<{key:string;cursors:(string|null)[]}>({key:filterKey,cursors:[null]});
 const cursors=paging.key===filterKey?paging.cursors:[null];
 const cursor=cursors.at(-1)??null;
 const q=useQuery({queryKey:[name,me.id,filterKey,cursor],queryFn:()=>load(cursor),retry:false,gcTime:0});
 if(q.isPending)return <Loading/>;
 if(q.error)return <><ErrorNote error={q.error}/><button type="button" className="btn btn-secondary" onClick={()=>void q.refetch()}>Try again</button></>;
 return <>
  {!q.data.items.length?<Empty>{filtered?noMatch:empty}</Empty>:
  <div className="table-wrap"><table className="table broker-list"><thead><tr>{head.map(h=><th scope="col" key={h}>{h}</th>)}</tr></thead>
  <tbody>{q.data.items.map(item=><tr key={item.id}>{row(item)}</tr>)}</tbody></table></div>}
  <div className="broker-actions">
   <button type="button" className="btn btn-secondary" disabled={q.isFetching||cursors.length===1} onClick={()=>setPaging({key:filterKey,cursors:cursors.slice(0,-1)})}>Previous page</button>
   <button type="button" className="btn btn-secondary" disabled={q.isFetching||!q.data.nextCursor} onClick={()=>{const next=q.data.nextCursor;if(next)setPaging({key:filterKey,cursors:[...cursors,next]});}}>Next page</button>
   <button type="button" className="btn btn-secondary" disabled={q.isFetching} onClick={()=>void q.refetch()}>Refresh</button>
  </div>
 </>;
}

// Staff may open a listing only as its reviewer or by owner override: never link to a "not found".
function ListingCell({id,number,canOpen}:{id:string;number:string;canOpen:boolean}){
 return <td>{canOpen?<Link to={`/listings/${id}`}><bdi>{number}</bdi></Link>:<><bdi>{number}</bdi><br/><span className="muted">Reviewer only</span></>}</td>;
}
function BrokerCell({id,name}:{id:string;name:string}){return <td className="broker-name"><Link to={`/deal-brokers/${id}`}><bdi>{name}</bdi></Link></td>;}
const columns=(head:(string|false)[])=>head.filter((h):h is string=>h!==false);

export function OpportunityList({brokerId,filters={}}:{brokerId?:string;filters?:Partial<OpportunityFilters>}){
 const country=useCountryName(),category=useCategoryName();
 return <PagedList name="broker-opportunities" filters={{brokerId,...filters}} load={cursor=>opportunities(cursor,{...filters,brokerId})}
  filtered={Object.values(filters).some(Boolean)} empty={brokerId?'This Deal Broker has not submitted a listing.':'No listings have been submitted.'} noMatch="No listings match these filters."
  head={columns(['Listing','Name',!brokerId&&'Deal Broker','Category','Route','Status','Funding target','Expected sale','Cycle (days)','Submitted on'])}
  row={r=><>
   <ListingCell id={r.id} number={r.listingNumber} canOpen={r.canOpen}/>
   <td className="broker-name"><bdi>{r.name}</bdi></td>
   {!brokerId&&<BrokerCell id={r.brokerId} name={r.brokerName}/>}
   <td>{category(r.categoryId)}</td>
   <td>{country(r.originCountryId)} to {country(r.destinationCountryId)}</td>
   <td><Status value={r.status}/></td>
   <td className="num"><bdi>{usd(r.fundingTargetCents)}</bdi></td>
   <td className="num"><bdi>{usd(r.expectedSaleCents)}</bdi></td>
   <td className="num">{r.cycleDays}</td>
   <td>{dateTime(r.submittedAt)}</td>
  </>}/>;
}

export function DealList({filters={}}:{filters?:Partial<DealFilters>}){
 return <PagedList name="broker-active-deals" filters={filters} load={cursor=>activeDeals(cursor,filters)}
  filtered={Object.values(filters).some(Boolean)} empty="No deals are funding or live." noMatch="No deals match these filters."
  head={['Listing','Name','Deal Broker','Status','Target','Funded','Remaining','Percent funded','Broker','Investors','Treasury','Live since']}
  row={r=><>
   <ListingCell id={r.id} number={r.listingNumber} canOpen={r.canOpen}/>
   <td className="broker-name"><bdi>{r.name}</bdi></td>
   <BrokerCell id={r.brokerId} name={r.brokerName}/>
   <td><Status value={r.status}/></td>
   {[r.targetCents,r.fundedCents,r.remainingCents].map((v,i)=><td className="num" key={i}><bdi>{usd(v)}</bdi></td>)}
   <td className="num">{r.fundedPercent}%</td>
   {[r.brokerCents,r.investorCents,r.treasuryCents].map((v,i)=><td className="num" key={i}><bdi>{usd(v)}</bdi></td>)}
   <td>{dateTime(r.liveAt)}</td>
  </>}/>;
}

export function pendingActions(r:Pick<CurrentShipment,'awaitingVerification'|'expensesAwaiting'|'changesAwaiting'>):string[]{
 const count=(n:number,one:string,many:string)=>n?[`${n} ${n===1?one:many}`]:[];
 return [...count(r.awaitingVerification,'step to verify','steps to verify'),...count(r.expensesAwaiting,'expense to decide','expenses to decide'),...count(r.changesAwaiting,'plan change open','plan changes open')];
}
export function ShipmentList({brokerId,filters={}}:{brokerId?:string;filters?:Partial<ShipmentFilters>}){
 const country=useCountryName();
 return <PagedList name="broker-shipments" filters={{brokerId,...filters}} load={cursor=>currentShipments(cursor,{...filters,brokerId})}
  filtered={Object.values(filters).some(Boolean)} empty="No shipments are in progress." noMatch="No shipments match these filters."
  head={columns(['Listing','Shipment',!brokerId&&'Deal Broker','Route','Stage','Current step','Planned date','Late','Pending actions'])}
  row={r=>{const pending=pendingActions(r);return <>
   <ListingCell id={r.listingId} number={r.listingNumber} canOpen={r.canOpen}/>
   <td className="broker-name"><bdi>{r.shipmentNumber}. {r.shipmentName}</bdi></td>
   {!brokerId&&<BrokerCell id={r.brokerId} name={r.brokerName}/>}
   <td>{country(r.originCountryId)} to {country(r.destinationCountryId)}</td>
   <td>{r.stageName??stages[r.stageNo]??'—'}</td>
   <td>{r.currentStep?<bdi>{r.currentStep}</bdi>:'No step left'}</td>
   <td>{dateTime(r.plannedAt)}</td>
   <td>{r.late?<Status value="late"/>:r.plannedAt?'On time':'—'}</td>
   <td>{pending.length?pending.join(', '):'None'}</td>
  </>;}}/>;
}

// Selected values live in the address bar; the typed broker name and search do not.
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
 return <>
  <form className="inline-form broker-filters" role="search" onSubmit={e=>e.preventDefault()}>
   {search&&<label className="field field-grow"><span className="label">{search}</span><input type="search" maxLength={100} autoComplete="off" value={state.typed.q} onChange={e=>state.type('q',e.target.value)}/></label>}
   <label className="field field-grow"><span className="label">Deal Broker name or party number</span><input type="search" maxLength={100} autoComplete="off" value={state.typed.broker} onChange={e=>state.type('broker',e.target.value)}/></label>
   {children}
   <button type="button" className="btn btn-secondary" disabled={!state.dirty} onClick={state.clear}>Clear filters</button>
  </form>
  {[state.typed.broker,state.typed.q].some(v=>v.trim().length===1)&&<p className="muted">Type at least 2 characters to search.</p>}
 </>;
}
function Select({label,value,onChange,options}:{label:string;value:string;onChange:(v:string)=>void;options:[string,string][]}){
 return <label className="field"><span className="label">{label}</span><select value={value} onChange={e=>onChange(e.target.value)}><option value="">All</option>{options.map(([key,text])=><option key={key} value={key}>{text}</option>)}</select></label>;
}
function OwnerPage({title,children}:{title:string;children:ReactNode}){
 const me=useMe();
 return <Page title={title}>{me.canReopenRegistrations===true?children:<Empty>Owner access required.</Empty>}</Page>;
}

function Opportunities(){
 const state=useFilters();
 const countries=useQuery({queryKey:['meta','countries'],queryFn:api.countries,staleTime:3600000});
 const categories=useQuery({queryKey:['meta','categories'],queryFn:api.categories,staleTime:3600000});
 const filters:OpportunityFilters={...state.applied,status:state.pick('status',v=>listingStatuses.includes(v)),
  categoryId:state.pick('categoryId',v=>uuid.test(v)),originCountryId:state.pick('originCountryId',v=>uuid.test(v)),destinationCountryId:state.pick('destinationCountryId',v=>uuid.test(v))};
 const countryOptions=(countries.data?.items??[]).map(c=>[c.id,c.name] as [string,string]);
 return <>
  <Filters state={state} search="Search listing name or number">
   <Select label="Status" value={filters.status} onChange={v=>state.choose('status',v)} options={listingStatuses.map(v=>[v,humanize(v)])}/>
   <Select label="Category" value={filters.categoryId} onChange={v=>state.choose('categoryId',v)} options={(categories.data?.items??[]).map(c=>[c.id,c.name])}/>
   <Select label="Origin" value={filters.originCountryId} onChange={v=>state.choose('originCountryId',v)} options={countryOptions}/>
   <Select label="Destination" value={filters.destinationCountryId} onChange={v=>state.choose('destinationCountryId',v)} options={countryOptions}/>
  </Filters>
  {countries.error&&<ErrorNote error={countries.error}/>}
  {categories.error&&<ErrorNote error={categories.error}/>}
  <Card><OpportunityList filters={filters}/></Card>
 </>;
}
function Deals(){
 const state=useFilters();
 const funding=state.pick('funding',v=>v==='full'||v==='partial');
 return <>
  <Filters state={state}>
   <Select label="Funding" value={funding} onChange={v=>state.choose('funding',v)} options={[['full','Fully funded'],['partial','Not fully funded']]}/>
  </Filters>
  <Card><DealList filters={{broker:state.applied.broker,funding}}/></Card>
 </>;
}
function Shipments(){
 const state=useFilters();
 const stage=state.pick('stage',v=>/^[0-6]$/.test(v)),lateOnly=state.pick('lateOnly',v=>v==='true');
 return <>
  <Filters state={state}>
   <Select label="Stage" value={stage} onChange={v=>state.choose('stage',v)} options={stages.map((name,i)=>[String(i),name])}/>
   <label className="checkbox"><input type="checkbox" checked={lateOnly==='true'} onChange={e=>state.choose('lateOnly',e.target.checked?'true':'')}/>Late only</label>
  </Filters>
  <Card><ShipmentList filters={{broker:state.applied.broker,stage,lateOnly}}/></Card>
 </>;
}
export function PostedOpportunitiesPage(){return <OwnerPage title="Posted Opportunities"><Opportunities/></OwnerPage>;}
export function ActiveDealsPage(){return <OwnerPage title="Active deals"><Deals/></OwnerPage>;}
export function CurrentShipmentsPage(){return <OwnerPage title="Current shipments"><Shipments/></OwnerPage>;}
