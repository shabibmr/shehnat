import {describe,expect,it,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {QueryClient,QueryClientProvider} from '@tanstack/react-query';
import {ProductsPage} from './ProductsPage';
import {emptyProduct,productFields,productProblem} from '../lib/masterPolicy';
const me={id:'staff',canReopenRegistrations:true,permissions:['settings.manage']};
vi.mock('../auth/auth',()=>({useMe:()=>me}));
const product={id:'p',code:'rice',name:'Basmati rice',category_id:'c',unit:'bag',description:null,hs_code:'100630',grade:'A',packaging:null,net_weight_kg:null,origin_country_id:null,shelf_life_days:null,storage_conditions:null,certificates:[],is_active:false,version:1,created_at:'',updated_at:''};
function render(owner=true){
 me.canReopenRegistrations=owner;
 const client=new QueryClient({defaultOptions:{queries:{retry:false,staleTime:Infinity}}});
 client.setQueryData(['products',{q:'',categoryId:''},0],{hasMore:false,items:[product]});
 client.setQueryData(['master-data','product-categories',0],{hasMore:false,items:[{id:'c',name:'Food',is_active:true,version:1}]});
 client.setQueryData(['units'],{items:[{id:'u',name:'carton',is_active:true},{id:'v',name:'retired',is_active:false}]});
 return renderToStaticMarkup(<QueryClientProvider client={client}><ProductsPage/></QueryClientProvider>);
}
describe('products page',()=>{
 it('lists products with their category and status',()=>{
  const html=render();
  for(const text of ['Basmati rice','Food','100630','Inactive','Add product'])expect(html).toContain(text);
 });
 it('offers only active units',()=>{
  const html=render();
  expect(html).toContain('<option value="carton">');
  expect(html).not.toContain('retired');
 });
 it('shows nothing to staff who are not the owner',()=>{
  const html=render(false);
  expect(html).toContain('Owner access required');
  expect(html).not.toContain('Basmati rice');
 });
});
describe('product draft',()=>{
 const valid={...emptyProduct,code:'rice',name:' Rice ',categoryId:'c',unit:'bag'};
 it('names the first problem',()=>{
  expect(productProblem(valid)).toBeNull();
  for(const bad of [{code:'Rice'},{unit:' '},{hsCode:'12'},{netWeightKg:'0'},{netWeightKg:'1.2345'},{shelfLifeDays:'4000'},{certificates:'x'.repeat(101)}])
   expect(productProblem({...valid,...bad})).not.toBeNull();
 });
 it('leaves blank optional fields out',()=>{
  expect(productFields(valid)).toEqual({code:'rice',name:'Rice',categoryId:'c',unit:'bag',active:true,certificates:[]});
  expect(productFields({...valid,shelfLifeDays:'30',certificates:'Origin\n\n Halal '})).toMatchObject({shelfLifeDays:30,certificates:['Origin','Halal']});
 });
});
