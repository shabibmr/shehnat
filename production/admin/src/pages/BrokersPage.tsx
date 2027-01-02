import {useEffect,useState} from 'react';
import {useQuery} from '@tanstack/react-query';
import {Link,useSearchParams} from 'react-router';
import {dealBrokers,type BrokerFilters} from '../api/dealBrokers';
import {api} from '../api/endpoints';
import {useCountryName} from '../api/reference';
import {useMe} from '../auth/auth';
import {Page,Card,Empty,Loading,ErrorNote,Status} from '../components/ui';
import {usd,dateTime,humanize} from '../lib/format';
import '../styles/deal-brokers.css';
import {ExportButtons} from '../components/ExportButtons';
import {dealBrokersReport} from '../lib/reports';

const roleStatuses=['active','suspended','revoked'];
const kycStatuses=['approved','pending','returned','rejected','expired'];
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

// Only known values from the address bar reach the API.
export function filtersFromUrl(params:URLSearchParams){
 const pick=(name:string,ok:(v:string)=>boolean)=>{const v=params.get(name)??'';return ok(v)?v:'';};
 return {status:pick('status',v=>roleStatuses.includes(v)),kycStatus:pick('kycStatus',v=>kycStatuses.includes(v)),countryId:pick('countryId',v=>uuid.test(v))};
}
// The search term stays out of the address bar: it can be a person's name or email.
export const searchTerm=(input:string)=>{const q=input.trim();return q.length>=2?q:'';};

export function BrokersPage(){
 const me=useMe(),owner=me.canReopenRegistrations===true;
 const [params,setParams]=useSearchParams();
 const [input,setInput]=useState(''),[q,setQ]=useState('');
 useEffect(()=>{const timer=setTimeout(()=>setQ(searchTerm(input)),300);return ()=>clearTimeout(timer);},[input]);
 const filters:BrokerFilters={q,...filtersFromUrl(params)};
 // Any filter change starts again from the first page.
 const filterKey=JSON.stringify(filters);
 const [paging,setPaging]=useState<{key:string;cursors:(string|null)[]}>({key:filterKey,cursors:[null]});
 const cursors=paging.key===filterKey?paging.cursors:[null];
 const cursor=cursors.at(-1)??null;
 const list=useQuery({queryKey:['deal-brokers',me.id,filterKey,cursor],queryFn:()=>dealBrokers(cursor,filters),enabled:owner,retry:false,gcTime:0});
 const countries=useQuery({queryKey:['meta','countries'],queryFn:api.countries,staleTime:3600000,enabled:owner});
 const country=useCountryName();
 if(!owner)return <Page title="Deal Brokers"><Empty>Owner access required.</Empty></Page>;
 const filtered=Object.values(filters).some(Boolean);
 const choose=(name:'status'|'kycStatus'|'countryId',value:string)=>setParams(current=>{const next=new URLSearchParams(current);if(value)next.set(name,value);else next.delete(name);return next;},{replace:true});
 return <Page title="Deal Brokers">
  <form className="inline-form broker-filters" role="search" onSubmit={e=>{e.preventDefault();setQ(searchTerm(input));}}>
   <label className="field field-grow"><span className="label">Search name, party number or email</span><input type="search" maxLength={100} autoComplete="off" value={input} onChange={e=>setInput(e.target.value)}/></label>
   <label className="field"><span className="label">Role status</span><select value={filters.status} onChange={e=>choose('status',e.target.value)}><option value="">All</option>{roleStatuses.map(v=><option key={v} value={v}>{humanize(v)}</option>)}</select></label>
   <label className="field"><span className="label">KYC</span><select value={filters.kycStatus} onChange={e=>choose('kycStatus',e.target.value)}><option value="">All</option>{kycStatuses.map(v=><option key={v} value={v}>{humanize(v)}</option>)}</select></label>
   <label className="field"><span className="label">Registration country</span><select value={filters.countryId} onChange={e=>choose('countryId',e.target.value)}><option value="">All</option>{countries.data?.items.map(c=><option key={c.id} value={c.id}>{c.name}</option>)}</select></label>
   <button type="button" className="btn btn-secondary" disabled={!input&&!filtered} onClick={()=>{setInput('');setQ('');setParams({},{replace:true});}}>Clear filters</button>
  </form>
  {input.trim().length===1&&<p className="muted">Type at least 2 characters to search.</p>}
  {countries.error&&<ErrorNote error={countries.error}/>}
  <ExportButtons report="deal-brokers" name="Deal Brokers" build={()=>dealBrokersReport(filters,country(filters.countryId||null))}/>
  <Card>
   {list.isPending?<Loading/>:list.error?<><ErrorNote error={list.error}/><button type="button" className="btn btn-secondary" onClick={()=>void list.refetch()}>Try again</button></>:<>
    {!list.data.items.length?<Empty>{filtered?'No Deal Brokers match these filters.':'No Deal Brokers yet.'}</Empty>:
    <div className="table-wrap"><table className="table broker-list"><thead><tr>{['Deal Broker','Party number','Contact','Country','KYC','Role status','Exposure limit','Exposure used','Live listings','Approved on'].map(h=><th scope="col" key={h}>{h}</th>)}</tr></thead>
    <tbody>{list.data.items.map(r=><tr key={r.id}>
     <td className="broker-name"><Link to={`/deal-brokers/${r.id}`}><bdi>{r.name??r.displayName}</bdi></Link></td>
     <td><bdi>{r.partyNumber}</bdi></td>
     <td className="broker-name"><bdi>{r.displayName}</bdi><br/><bdi className="muted">{r.email}</bdi></td>
     <td>{country(r.countryId)}</td>
     <td><Status value={r.kycStatus}/></td>
     <td><Status value={r.status}/></td>
     <td className="num"><bdi>{usd(r.limit)}</bdi></td>
     <td className="num"><bdi>{usd(r.used)}</bdi></td>
     <td className="num">{r.liveListings}</td>
     <td>{dateTime(r.approvedAt)}</td>
    </tr>)}</tbody></table></div>}
    <div className="broker-actions">
     <button type="button" className="btn btn-secondary" disabled={list.isFetching||cursors.length===1} onClick={()=>setPaging({key:filterKey,cursors:cursors.slice(0,-1)})}>Previous page</button>
     <button type="button" className="btn btn-secondary" disabled={list.isFetching||!list.data.nextCursor} onClick={()=>{const next=list.data.nextCursor;if(next)setPaging({key:filterKey,cursors:[...cursors,next]});}}>Next page</button>
     <button type="button" className="btn btn-secondary" disabled={list.isFetching} onClick={()=>void list.refetch()}>Refresh</button>
    </div>
   </>}
  </Card>
 </Page>;
}
