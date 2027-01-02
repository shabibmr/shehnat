import {test,expect} from '@playwright/test';
const staff='00000000-0000-4000-8000-000000000002',party='01900000-0000-7000-8000-000000000001',country='01900000-0000-7000-8000-000000000003',request='01900000-0000-7000-8000-00000000000b';
const doc=n=>`01900000-0000-7000-8000-0000000000${n}`;
const me={id:staff,accountType:'staff',partyId:null,permissions:['application.review'],canReopenRegistrations:false};
const identity={id:staff,email:'maker@example.invalid',username:null,displayName:'Synthetic maker',roles:['reviewer'],roleNames:['reviewer']};

test('create a Deal Broker, upload the documents, and submit once the identity check is approved',async({page})=>{
 const sent=[],documents=[];
 let kycStatus='not_submitted',status='draft';
 await page.route('**/api/v1/**',async route=>{
  const url=new URL(route.request().url()),p=url.pathname,method=route.request().method(),root='/api/v1/staff/broker-registrations';
  const fulfill=(json,code=200)=>route.fulfill({json,status:code});
  if(p==='/api/v1/me')return fulfill(me);
  if(p==='/api/v1/staff/identity')return fulfill(identity);
  if(p==='/api/v1/staff/notifications')return fulfill({items:[],nextCursor:null,unreadCount:'0'});
  if(p==='/api/v1/meta/countries')return fulfill({items:[{id:country,iso2:'IN',name:'India'}]});
  if(p===root&&method==='GET')return fulfill({items:[{id:request,partyId:party,partyNumber:'P-1',displayName:'Amina Trading',email:'amina@example.invalid',signedIn:false,kycStatus,status,startedAt:'2027-01-02T00:00:00Z'}],hasMore:false,nextCursor:null});
  if(p===root&&method==='POST'){sent.push(route.request().postDataJSON());return fulfill({partyId:party},201);}
  if(p===`${root}/${party}`&&method==='GET')return fulfill({partyId:party,displayName:'Amina Trading',email:'amina@example.invalid',signedIn:kycStatus==='approved',kycStatus,status,version:1,decisionReason:null,documents,submitted:null});
  if(p===`${root}/${party}/documents`){
   const b=route.request().postDataJSON();documents.unshift({documentVersionId:doc(10+documents.length),documentType:b.documentType,filename:b.filename,uploadedAt:'2027-01-02T00:00:00Z'});
   return fulfill({documentId:party,documentVersionId:documents[0].documentVersionId,scanStatus:'clean'},201);
  }
  if(p===`${root}/${party}/submission`){sent.push(route.request().postDataJSON());status='submitted';return fulfill({approvalRequestId:request,status});}
  return fulfill({code:'not_found',requestId:'test-unexpected'},404);
 });
 await page.goto('/brokers');
 await page.getByLabel('Bearer token').fill('synthetic-token');
 await page.getByRole('button',{name:'Use token'}).click();
 const main=page.getByRole('main');

 await main.getByRole('link',{name:'Registrations in progress'}).click();
 await expect(main.getByRole('link',{name:'Amina Trading'})).toBeVisible();
 await main.getByRole('link',{name:'Create Deal Broker'}).click();
 await main.getByLabel('Email',{exact:true}).fill('amina@example.invalid');
 await main.getByLabel('Email again').fill('amina@example.invalid');
 await main.getByLabel(/first name/i).fill('Amina');
 await main.getByLabel('Full name to show').fill('Amina Trading');
 await main.getByRole('button',{name:'Create Deal Broker'}).click();
 await expect(page).toHaveURL(new RegExp(`/brokers/registrations/${party}$`));

 for(const [kind,name] of [['Trading evidence','trading.pdf'],['Trade licence','licence.pdf'],['Signed agreement','agreement.pdf']]){
  await main.getByRole('combobox').first().selectOption({label:kind});
  await main.locator('input[type=file]').setInputFiles({name,mimeType:'application/pdf',buffer:Buffer.from('%PDF-1.4')});
  await main.getByRole('button',{name:/upload/i}).click();
  await expect(main.getByText(name).first()).toBeVisible();
 }
 await main.getByLabel('Trader type').selectOption('business');
 await main.getByLabel('Trading name').fill('Amina Trading LLC');
 await main.getByLabel('Registration country').selectOption(country);
 await main.getByLabel('Registration number').fill('R-1');
 await main.getByLabel('Trading activities').fill('Rice');
 await main.getByLabel('Years of experience').fill('3');
 await main.getByLabel('Previous shipments').fill('4');
 await main.getByRole('checkbox').check();
 const submit=main.getByRole('button',{name:'Submit for review'});
 await expect(submit).toBeDisabled();
 await page.screenshot({path:'test-results/broker-registration.png',fullPage:true});

 // The identity check is approved; a refetch keeps what was typed.
 kycStatus='approved';
 await main.getByRole('combobox').first().selectOption({label:'Trade licence'});
 await main.locator('input[type=file]').setInputFiles({name:'licence-2.pdf',mimeType:'application/pdf',buffer:Buffer.from('%PDF-1.4')});
 await main.getByRole('button',{name:/upload/i}).click();
 await expect(submit).toBeEnabled();
 await submit.click();
 await expect(main.getByText('This registration is waiting for review.')).toBeVisible();
 expect(sent).toEqual([
  {email:'amina@example.invalid',firstName:'Amina',displayName:'Amina Trading'},
  {version:1,traderType:'business',tradingName:'Amina Trading LLC',registrationCountryId:country,registrationNumber:'R-1',activities:'Rice',yearsOfExperience:3,previousShipmentCount:4,documentVersionId:doc(10),licenceVersionId:doc(13),agreementVersionId:doc(12),acknowledged:true},
 ]);
});
