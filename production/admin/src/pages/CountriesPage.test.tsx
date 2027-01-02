import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {CountriesPage} from './CountriesPage';
import {CurrenciesPage} from './CurrenciesPage';
import {countryProblem,currencyProblem,emptyCountry,emptyCurrency} from '../lib/masterPolicy';
const me={id:'staff',canReopenRegistrations:true,permissions:['settings.manage']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
function render(page:React.ReactNode,owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['countryMasters'],{items:[{id:'c',iso2:'ZZ',iso3:'ZZZ',name:'Synthetic land',phone_code:null,is_active:false,version:1,restrictions:['shipment_origin']}]});
 client.setQueryData(['currencies'],{items:[{id:'m',code:'ZZZ',name:'Synthetic money',symbol:null,minor_units:2,is_active:true,version:1}]});
 return renderToStaticMarkup(<QueryClientProvider client={client}>{page}</QueryClientProvider>);
}
describe('country and currency pages',()=>{
 it('lists countries with status and restrictions',()=>{
  const html=render(<CountriesPage/>);
  for(const text of ['Synthetic land','Inactive','Shipment origin','Add country'])expect(html).toContain(text);
 });
 it('lists currencies and says amounts stay in US dollars',()=>{
  const html=render(<CurrenciesPage/>);
  for(const text of ['Synthetic money','US dollars','Add currency'])expect(html).toContain(text);
 });
 it('shows nothing to staff who are not the owner',()=>{
  for(const page of [<CountriesPage/>,<CurrenciesPage/>]){
   const html=render(page,false);
   expect(html).toContain('Owner access required');
   expect(html).not.toContain('Synthetic');
  }
 });
 it('names the first problem with a draft',()=>{
  const country={...emptyCountry,iso2:'AE',iso3:'ARE',name:'Emirates'};
  expect(countryProblem(country)).toBeNull();
  for(const bad of [{iso2:'ae'},{iso3:'AE'},{name:' '},{phoneCode:'971'}])expect(countryProblem({...country,...bad})).not.toBeNull();
  const currency={...emptyCurrency,code:'AED',name:'Dirham'};
  expect(currencyProblem(currency)).toBeNull();
  for(const bad of [{code:'aed'},{name:''},{symbol:'x'.repeat(9)},{minorUnits:'5'}])expect(currencyProblem({...currency,...bad})).not.toBeNull();
 });
});
