import {test,expect} from '@playwright/test';
import {readFile} from 'node:fs/promises';
const id=n=>'00000000-0000-4000-8000-'+String(n).padStart(12,'0');
const at='2027-01-02T03:04:00Z',cursor=id(900);
const investor=n=>({partyId:id(n),partyNumber:'P-'+n,displayName:n===1?'محمد الأحمد':'Synthetic '+n,email:'i'+n+'@example.invalid',status:'active',kycStatus:'approved',idExpiryDate:'2028-01-01',dealBroker:false,createdAt:at});
async function install(page,{refuse=false}={}){
 const records=[],audits=[];
 await page.route('**/api/v1/**',async route=>{
  const req=route.request(),url=new URL(req.url()),p=url.pathname,reply=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return reply({id:id(50),accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:true});
  if(p==='/api/v1/staff/identity')return reply({id:id(50),email:'owner@example.invalid',username:null,displayName:'Synthetic owner',roles:['owner'],roleNames:['owner']});
  if(p==='/api/v1/staff/notifications')return reply({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/staff/investors')return reply(url.searchParams.get('cursor')===cursor?{items:[investor(3)],nextCursor:null}:{items:[investor(1),investor(2)],nextCursor:cursor});
  if(p==='/api/v1/staff/audit-log')return reply({items:[],hasMore:false,nextCursor:null});
  if(p==='/api/v1/staff/audit-log/export'){audits.push(req.postDataJSON());return reply({exportId:id(70),exportedAt:at,count:1,items:[{id:id(71),actor_id:id(50),actor_kind:'user',action:'synthetic.action',entity_type:'synthetic',entity_id:id(72),created_at:at}]});}
  if(p==='/api/v1/staff/exports'){records.push(req.postDataJSON());return refuse?reply({code:'internal_error',requestId:'synthetic-export'},500):reply({exportId:id(60),exportedAt:at},201);}
  return reply({code:'not_found'},404);
 });
 return {records,audits};
}
async function signIn(page,path){
 await page.goto(path);await page.getByLabel('Bearer token').fill('synthetic');await page.getByRole('button',{name:'Use token'}).click();
}
async function save(page,name){
 const wait=page.waitForEvent('download');await page.getByRole('button',{name}).click();
 const d=await wait;return {name:d.suggestedFilename(),bytes:await readFile(await d.path())};
}
test('a list exports every page as PDF and Excel, and each export is recorded first',async({page})=>{
 const {records}=await install(page);await signIn(page,'/investors/directory');
 const pdf=await save(page,'Export PDF: Investor directory');
 expect(pdf.name).toBe('shehnat-investor-directory-2027-01-02.pdf');expect(pdf.bytes.subarray(0,5).toString()).toBe('%PDF-');
 const xlsx=await save(page,'Export Excel: Investor directory');
 expect(xlsx.name).toBe('shehnat-investor-directory-2027-01-02.xlsx');expect(xlsx.bytes.subarray(0,2).toString()).toBe('PK');
 expect(records).toEqual(['pdf','xlsx'].map(format=>({report:'investors',format,rows:3})));
 if(process.env.EXPORT_SHOT)await page.screenshot({path:process.env.EXPORT_SHOT});
 await page.setViewportSize({width:320,height:800});
 expect(await page.locator('main .page').evaluate(e=>e.scrollWidth<=e.clientWidth+1)).toBe(true);
});
test('no file is saved when the export cannot be recorded',async({page})=>{
 const {records}=await install(page,{refuse:true});await signIn(page,'/investors/directory');
 let saved=false;page.on('download',()=>{saved=true;});
 await page.getByRole('button',{name:'Export Excel: Investor directory'}).click();
 await expect(page.getByRole('alert')).toContainText('synthetic-export');
 await expect(page.getByRole('button',{name:'Export Excel: Investor directory'})).toBeEnabled();
 expect(records).toHaveLength(1);expect(saved).toBe(false);
});
test('the audit log needs a reason and is recorded once, by its own export',async({page})=>{
 const {records,audits}=await install(page);await signIn(page,'/audit-log');
 await page.getByLabel('From date (UTC)',{exact:true}).fill('2026-12-01');
 await page.getByLabel('Before date (UTC, exclusive)',{exact:true}).fill('2026-12-02');
 await page.getByRole('button',{name:'Search',exact:true}).click();
 await expect(page.getByRole('button',{name:'Export PDF: Audit log'})).toBeDisabled();
 await page.getByLabel('Export audit reason (required)').fill('Synthetic review');
 const pdf=await save(page,'Export PDF: Audit log');
 expect(pdf.name).toBe('shehnat-audit-log-2027-01-02.pdf');
 expect(audits).toHaveLength(1);expect(audits[0].reason).toBe('Synthetic review');expect(records).toHaveLength(0);
});
