import {test,expect} from '@playwright/test';
import {readFile} from 'node:fs/promises';

const owner='00000000-0000-4000-8000-000000000001';
const reviewer='00000000-0000-4000-8000-000000000002';
const id='01900000-0000-7000-8000-000000000003';
const date='2026-12-01T12:00:00Z';
const row={id,actor_id:owner,actor_kind:'user',action:'synthetic.'+'x'.repeat(150),entity_type:'synthetic',entity_id:id,created_at:date};
const marker={id,created_at:date,delivered_at:date,read_at:null,kind:'approval_assigned'};
async function signIn(page,token,path){
 if(path)await page.goto(path);
 await page.getByLabel('Bearer token').fill(token);
 await page.getByRole('button',{name:'Use token'}).click();
}
async function install(page,{onExport,failSearch=false}={}){
 let readAt=null,failed=false;
 const exports=[],reads=[];
 await page.route('**/api/v1/**',async route=>{
  const req=route.request(),url=new URL(req.url()),p=url.pathname;
  const isOwner=req.headers().authorization==='Bearer synthetic-owner';
  const actor=isOwner?owner:reviewer;
  const reply=(json,status=200)=>route.fulfill({json,status});
  if(p==='/api/v1/me')return reply({id:actor,accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:isOwner});
  if(p==='/api/v1/staff/identity')return reply({id:actor,email:'synthetic@example.invalid',username:null,displayName:isOwner?'Synthetic owner':'Synthetic reviewer',roles:[isOwner?'owner':'reviewer'],roleNames:[isOwner?'owner':'reviewer']});
  if(p==='/api/v1/staff/overrun/capabilities')return reply({code:'forbidden'},403);
  if(p==='/api/v1/staff/audit-log'){
   if(!isOwner)return reply({code:'forbidden'},403);
   if(failSearch&&!failed){failed=true;return reply({code:'internal_error',requestId:'synthetic-audit'},500);}
   return reply({items:[row],hasMore:false,nextCursor:null});
  }
  if(p==='/api/v1/staff/audit-log/export'){
   if(!isOwner)return reply({code:'forbidden'},403);
   exports.push(req.postDataJSON());
   if(onExport)await onExport();
   return reply({exportId:id,exportedAt:date,count:1,items:[{...row,details:{secret:'not-for-export'}}]});
  }
  if(p==='/api/v1/staff/notifications'){
   const unread=url.searchParams.get('unread')==='true';
   return reply({items:isOwner&&(!unread||!readAt)?[{...marker,read_at:readAt,payload:{secret:'not-for-display'}}]:[],nextCursor:null,unreadCount:isOwner&&!readAt?'1':'0'});
  }
  if(p==='/api/v1/staff/notifications/'+id+'/read'){
   reads.push(actor);
   if(!isOwner)return reply({code:'not_found'},404);
   readAt??=date;return reply({id,readAt});
  }
  return reply({code:'not_found'},404);
 });
 return {exports,reads};
}
async function boundedSearch(page){
 await page.getByLabel('From date (UTC)',{exact:true}).fill('2026-12-01');
 await page.getByLabel('Before date (UTC, exclusive)',{exact:true}).fill('2026-12-02');
 await page.getByRole('button',{name:'Search',exact:true}).click();
 await page.getByLabel('Export audit reason (required)').fill('Synthetic review');
}
test('audit export requires applied filters and omits raw details',async({page})=>{
 const {exports}=await install(page);
 await signIn(page,'synthetic-owner','/audit-log');
 await boundedSearch(page);
 const button=page.getByRole('button',{name:'Export matching interval (JSON)'});
 await expect(button).toBeEnabled();
 await page.getByLabel('Exact action').fill('audit.export');
 await expect(button).toBeDisabled();
 await expect(page.getByText('Search to apply the edited filters before exporting.')).toBeVisible();
 expect(exports).toHaveLength(0);
 await page.getByRole('button',{name:'Search',exact:true}).click();
 await page.getByLabel('Export audit reason (required)').fill('Synthetic review');
 const downloadPromise=page.waitForEvent('download');
 await button.click();
 const download=await downloadPromise;
 expect(download.suggestedFilename()).toBe('shehnat-audit-'+id+'.json');
 const json=JSON.parse(await readFile(await download.path(),'utf8'));
 expect(json.items).toEqual([row]);
 expect(exports).toEqual([{from:'2026-12-01T00:00:00Z',to:'2026-12-02T00:00:00Z',reason:'Synthetic review',action:'audit.export'}]);
 await expect(page.getByText('Audit export download requested.')).toBeVisible();
 await expect(page.getByLabel('Export audit reason (required)')).toHaveValue('');
});
test('audit search recovery and scoped table at five viewport sizes',async({page})=>{
 await install(page,{failSearch:true});
 await signIn(page,'synthetic-owner','/audit-log');
 await expect(page.getByRole('alert')).toContainText('synthetic-audit');
 await page.getByRole('button',{name:'Retry search'}).click();
 const region=page.getByRole('region',{name:'Recorded audit events'});
 await expect(region).toBeVisible();
 for(const width of [320,360,768,1024,1440]){
  await page.setViewportSize({width,height:900});
  expect(await page.locator('main .page').evaluate(e=>e.scrollWidth<=e.clientWidth+1)).toBe(true);
  await region.focus();
  await expect(region).toBeFocused();
  const search=page.getByRole('button',{name:'Search',exact:true});
  expect((await search.boundingBox()).height).toBeGreaterThanOrEqual(44);
 }
});
test('an in-flight owner export cannot download after sign-out and staff replacement',async({page})=>{
 let started,release;
 const requested=new Promise(resolve=>{started=resolve;});
 const held=new Promise(resolve=>{release=resolve;});
 await page.addInitScript(()=>{
  window.auditDownloadCount=0;
  const original=URL.createObjectURL.bind(URL);
  URL.createObjectURL=blob=>{if(blob.type==='application/json')window.auditDownloadCount++;return original(blob);};
 });
 await install(page,{onExport:async()=>{started();await held;}});
 await signIn(page,'synthetic-owner','/audit-log');
 await boundedSearch(page);
 await page.getByRole('button',{name:'Export matching interval (JSON)'}).click();
 await requested;
 try{
  await page.getByRole('button',{name:'Sign out'}).click();
  await signIn(page,'synthetic-reviewer');
  await expect(page.getByText('Owner access required.')).toBeVisible();
  const response=page.waitForResponse(r=>r.url().endsWith('/staff/audit-log/export'));
  release();
  await (await response).finished();
  await expect(page.getByText('Audit export download requested.')).toHaveCount(0);
  expect(await page.evaluate(()=>window.auditDownloadCount)).toBe(0);
 }finally{release();}
});
test('read feedback and persisted marker stay scoped to the signed-in recipient',async({page})=>{
 const {reads}=await install(page);
 await signIn(page,'synthetic-owner','/notifications');
 await page.getByRole('combobox',{name:'Show'}).selectOption('unread');
 await expect(page.getByText('Review assigned to you')).toBeVisible();
 const button=page.getByRole('button',{name:'Mark as read'});
 await expect(button).toHaveAccessibleDescription(/Review assigned to you/);
 await button.click();
 const feedback=page.getByText('Notification marked as read.');
 await expect(feedback).toBeVisible();
 await expect(feedback).toBeFocused();
 await expect(page.getByText('No notifications on this page.')).toBeVisible();
 await page.reload();
 await expect(page.getByText('Review assigned to you')).toBeVisible();
 await expect(page.getByRole('button',{name:'Mark as read'})).toHaveCount(0);
 await page.getByRole('button',{name:'Sign out'}).click();
 await signIn(page,'synthetic-reviewer');
 await expect(page.getByText('No notifications on this page.')).toBeVisible();
 await expect(page.getByText('Review assigned to you')).toHaveCount(0);
 expect(reads).toEqual([owner]);
});
