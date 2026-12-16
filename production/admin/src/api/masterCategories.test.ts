import {afterEach,describe,expect,it,vi} from 'vitest';
import {api} from './endpoints';
import {setTokenProvider} from './client';
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);});
describe('expense category master-data routing',()=>{
 const body={id:'01900000-0000-7000-8000-000000000001',version:2,code:'freight',name:'Freight',active:true,sortOrder:10,reason:'Correct expense classification'};
 it('uses isolated expense read and write routes and preserves product default',async()=>{
  const mock=vi.fn(async(_path:string,_init?:RequestInit)=>Response.json({id:body.id,version:3,items:[],hasMore:false}));
  vi.stubGlobal('fetch',mock);setTokenProvider(async()=> 'synthetic-token');
  await api.masterData('expense-categories',100);
  await api.saveCategory(body,'expense-categories');
  await api.saveCategory(body);
  expect(mock.mock.calls.map(call=>call[0])).toEqual(['/api/v1/staff/master-data/expense-categories?offset=100','/api/v1/staff/master-data/expense-categories/categories','/api/v1/staff/master-data/product-categories/categories']);
  expect(mock).toHaveBeenNthCalledWith(2,expect.any(String),expect.objectContaining({method:'POST',body:JSON.stringify(body),headers:expect.objectContaining({Authorization:'Bearer synthetic-token'})}));
 });
 it('surfaces stale versions without automatically replaying a save',async()=>{
  const mock=vi.fn(async()=>Response.json({code:'stale_version'},{status:409}));
  vi.stubGlobal('fetch',mock);setTokenProvider(async()=> 'synthetic-token');
  await expect(api.saveCategory(body,'expense-categories')).rejects.toMatchObject({status:409,code:'stale_version'});
  expect(mock).toHaveBeenCalledTimes(1);
 });
});
