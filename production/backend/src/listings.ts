import {adminRemainingResponses} from './admin-read-contracts.js';
import {adminListingResponses} from './admin-read-contracts.js';
import type {FastifyInstance} from 'fastify';
import type {Pool,PoolClient} from 'pg';
import {actor,customer,permission,staff,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'};
const str=(max:number)=>({type:'string',minLength:1,maxLength:max});
const int=(min:number,max:number)=>({type:'integer',minimum:min,maximum:max});
const cents={type:'string',pattern:'^(0|[1-9][0-9]{0,11})$'};
const body=(properties:Record<string,unknown>,required:string[])=>({type:'object',additionalProperties:false,properties,required});
const arr=(items:unknown,min:number,max:number)=>({type:'array',items,minItems:min,maxItems:max});
const security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
interface Step{name:string;ownerKind:string;durationDays:number;costCents:string;stageNo?:number;templateItemId?:string;verificationRequired:boolean;requiredDocuments:string[]}
interface Item{description:string;quantity:string;unit:string}
interface Shipment{name:string;startDays:number;goodsCostCents:string;saleCents:string;containerDescription?:string;productName?:string;hsCode?:string;gradeSpec?:string;containerType?:string;temperatureHandling?:string;incoterm?:string;portOfLoading?:string;portOfDischarge?:string;packaging?:string;requiredCertificates?:string;items:Item[];steps:Step[]}
interface Plan{version:number;name:string;categoryId:string;originCountryId:string;destinationCountryId:string;managerCapitalPct:number;investorProfitPct:number;minimumInvestmentCents:string;financialRuleVersionId:string;buyerName:string;buyerCountryId:string;supplierName?:string;supplierCountryId?:string;singleContainer?:boolean;unpinned?:boolean;shipments:Shipment[];documentVersionIds:string[]}
const stepSchema=body({name:str(200),ownerKind:{type:'string',enum:['manager','operations']},durationDays:int(0,365),costCents:cents,stageNo:int(1,5),templateItemId:uuid,verificationRequired:{type:'boolean'},requiredDocuments:{...arr(str(100),0,20),uniqueItems:true}},['name','ownerKind','durationDays','costCents','verificationRequired','requiredDocuments']);
const itemSchema=body({description:str(300),quantity:{type:'string',pattern:'^[0-9]{1,12}(\\.[0-9]{1,6})?$'},unit:str(40)},['description','quantity','unit']);
const containerTypes=['20ft Dry','40ft Dry','40ft High Cube','20ft Reefer','40ft Reefer'];
const incoterms=['FOB','CIF','CFR','EXW','DAP','DDP'];
const shipmentSchema=body({name:str(200),startDays:int(0,365),goodsCostCents:cents,saleCents:cents,containerDescription:str(200),productName:str(200),hsCode:str(32),gradeSpec:str(300),containerType:{type:'string',enum:containerTypes},temperatureHandling:str(200),incoterm:{type:'string',enum:incoterms},portOfLoading:str(150),portOfDischarge:str(150),packaging:str(200),requiredCertificates:str(500),items:arr(itemSchema,1,100),steps:arr(stepSchema,5,100)},['name','startDays','goodsCostCents','saleCents','items','steps']);
const planSchema=body({version:int(1,2147483647),name:str(200),categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,managerCapitalPct:int(20,90),investorProfitPct:int(40,95),minimumInvestmentCents:cents,financialRuleVersionId:uuid,buyerName:str(200),buyerCountryId:uuid,supplierName:str(200),supplierCountryId:uuid,singleContainer:{type:'boolean'},unpinned:{type:'boolean'},shipments:arr(shipmentSchema,1,20),documentVersionIds:{...arr(uuid,0,20),uniqueItems:true}},['version','name','categoryId','originCountryId','destinationCountryId','managerCapitalPct','investorProfitPct','minimumInvestmentCents','financialRuleVersionId','buyerName','buyerCountryId','shipments','documentVersionIds']);
const stageDatePattern='^[0-9]{4}-[0-9]{2}-[0-9]{2}$';
const stageDatesSchema={type:'object',additionalProperties:false,properties:{'0':{type:['string','null'],pattern:stageDatePattern},'1':{type:['string','null'],pattern:stageDatePattern},'2':{type:['string','null'],pattern:stageDatePattern},'3':{type:['string','null'],pattern:stageDatePattern},'4':{type:['string','null'],pattern:stageDatePattern},'5':{type:['string','null'],pattern:stageDatePattern},'6':{type:['string','null'],pattern:stageDatePattern}}};
const docPurposes=['listing_evidence','trade_po','trade_so','certificate','inspection_report','bill_of_lading','packing_list','invoice'];
export function planTotals(plan:Pick<Plan,'shipments'|'minimumInvestmentCents'|'singleContainer'>){
 if(plan.singleContainer&&(plan.shipments.length!==1||plan.shipments[0].startDays!==0||plan.shipments[0].items.length!==1))throw new ApiError(422,'single_container_constraint');
 let target=0n,sale=0n,cycle=0;
 for(const sh of plan.shipments){
 const g=BigInt(sh.goodsCostCents),s=BigInt(sh.saleCents);
 if(g<=0n||s<=0n||sh.items.some(i=>Number(i.quantity)<=0))throw new ApiError(422,'invalid_shipment_amount');
 target+=g;sale+=s;
 let duration=sh.startDays;
 const stages=new Set<number>();
 for(const st of sh.steps){target+=BigInt(st.costCents);duration+=st.durationDays;if(st.stageNo!==undefined)stages.add(st.stageNo)}
 if([1,2,3,4,5].some(n=>!stages.has(n)))throw new ApiError(422,'missing_stage_tags');
 cycle=Math.max(cycle,duration);
 }
 const min=BigInt(plan.minimumInvestmentCents);
 if(target<100000n||target>1000000000n||min<=0n||min>target||cycle<1||cycle>365)throw new ApiError(422,'invalid_plan_totals');
 return {target:target.toString(),sale:sale.toString(),cycle,gross:(sale-target).toString()};
}
async function lockedListing(c:PoolClient,actorId:string,id:string,staffMode:boolean){try{return (await c.query('SELECT * FROM public.trade_lock_listing_detail($1,$2,$3)',[actorId,id,staffMode])).rows[0]}catch(e){const code=(e as {code?:string}).code;if(code==='P0002')throw new ApiError(404,'not_found');if(code==='42501')throw new ApiError(403,'forbidden');throw e}}
async function detail(c:PoolClient,l:any){
 const v=(await c.query('SELECT * FROM listing_versions WHERE listing_id=$1 AND revision=$2',[l.id,l.current_revision])).rows[0];
 if(!v)return {listing:l,plan:null};
 const shipments=(await c.query('SELECT * FROM shipments WHERE listing_version_id=$1 ORDER BY shipment_number',[v.id])).rows;
 for(const sh of shipments){sh.items=(await c.query('SELECT * FROM shipment_items WHERE shipment_id=$1 ORDER BY id',[sh.id])).rows;sh.steps=(await c.query('SELECT st.*,s.stage_no FROM shipment_steps st LEFT JOIN shipment_stages s ON s.id=st.stage_id WHERE shipment_id=$1 ORDER BY sequence_no',[sh.id])).rows;for(const st of sh.steps)st.requirements=(await c.query('SELECT document_type,required FROM shipment_step_requirements WHERE step_id=$1 ORDER BY document_type',[st.id])).rows;}
 return {listing:l,plan:v,shipments,parties:(await c.query('SELECT role_code,counterparty_name,country_id FROM listing_parties WHERE listing_version_id=$1 ORDER BY role_code',[v.id])).rows,evidence:(await c.query('SELECT document_version_id,purpose,investor_visible FROM document_links WHERE listing_version_id=$1',[v.id])).rows,estimatedStageDates:v.estimated_stage_dates??null,totals:(await c.query('SELECT * FROM listing_plan_totals WHERE listing_version_id=$1',[v.id])).rows[0]};
}
export function registerListings(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get<{Querystring:{templateOffset?:string}}>('/api/v1/meta/listing-options',{schema:{security,querystring:body({templateOffset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 const options={stages:(await pool.query('SELECT stage_no,code,name FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5 ORDER BY stage_no')).rows,rules:(await pool.query("SELECT id,code,revision,status FROM financial_rule_versions WHERE code='listing_settlement' AND status IN ('draft','approved') ORDER BY revision DESC")).rows};
 if(req.query.templateOffset===undefined)return options;
 if(!a.permissions.includes('listing.create'))return {...options,templatePage:null};
 try{const page=await pool.query('SELECT public.configuration_published_step_items($1,$2) result',[a.id,Number(req.query.templateOffset)]);return {...options,templatePage:page.rows[0].result};}
 catch(e){if((e as {code?:string}).code==='42501')return {...options,templatePage:null};throw e;}
 });
 app.post('/api/v1/me/listings',{schema:{security}},async(req,reply)=>{const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);const result=await tx(pool,async c=>{try{const r=await c.query('SELECT public.trade_create_listing_draft($1) result',[a.id]);return r.rows[0].result}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'manager_required');throw e}});return reply.code(201).send(result)});
 app.get<{Querystring:{limit?:string;offset?:string}}>('/api/v1/me/listings',{schema:{security,querystring:body({limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,5})$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const partyId=customer(a);reply.header('Cache-Control','no-store');
 const limit=Number(req.query.limit??100),offset=Number(req.query.offset??0);
 const r=await pool.query('SELECT l.id,l.listing_number,l.status,l.current_revision,l.version,v.name,v.funding_target_cents,v.estimated_stage_dates FROM listings l LEFT JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision WHERE l.manager_party_id=$1 AND l.deleted_at IS NULL ORDER BY l.created_at DESC,l.id DESC OFFSET $2 LIMIT $3',[partyId,offset,limit+1]);
 const countRes=await pool.query('SELECT count(*)::int AS total FROM listings WHERE manager_party_id=$1 AND deleted_at IS NULL',[partyId]);
 return {items:r.rows.slice(0,limit),hasMore:r.rows.length>limit,offset,limit,total:countRes.rows[0]?.total??0};
 });
 app.get<{Querystring:{categoryId:string;originCountryId:string;destinationCountryId:string}}>('/api/v1/me/listings/step-template-suggestion',{schema:{security,querystring:body({categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid},['categoryId','originCountryId','destinationCountryId'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);reply.header('Cache-Control','no-store');
 try{return (await pool.query('SELECT public.listing_route_step_suggestion($1,$2,$3,$4) result',[a.id,req.query.categoryId,req.query.originCountryId,req.query.destinationCountryId])).rows[0].result}
 catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='23514')throw new ApiError(422,err.message==='same_country'?'same_country':'invalid_route');throw e}
 });
 app.delete<{Params:{id:string};Querystring:{version:string}}>('/api/v1/me/listings/:id',{schema:{security,params,querystring:body({version:{type:'string',pattern:'^[1-9][0-9]{0,9}$'}},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_delete_listing_draft($1,$2,$3) result',[a.id,req.params.id,Number(req.query.version)])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,err.message==='already_submitted'?'already_submitted':'stale_draft');if(err.code==='22023')throw new ApiError(400,'invalid_version');throw e}});
 });
 app.put<{Params:{id:string};Body:{version:number;estimatedStageDates:Record<string,string|null>}}>('/api/v1/me/listings/:id/stage-dates',{schema:{security,params,body:body({version:int(1,2147483647),estimatedStageDates:stageDatesSchema},['version','estimatedStageDates'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_save_listing_stage_dates($1,$2,$3,$4::jsonb) result',[a.id,req.params.id,req.body.version,JSON.stringify(req.body.estimatedStageDates)])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,err.message==='stage_dates_not_editable'?'stage_dates_not_editable':'stale_listing');if(err.code==='22023'||err.code==='22007'||err.code==='22008')throw new ApiError(400,'invalid_stage_dates');throw e}});
 });
 app.get<{Params:{id:string}}>('/api/v1/me/listings/:id/documents',{schema:{security,params}},async(req,reply)=>{
 const a=await actor(req,pool,verify);customer(a);reply.header('Cache-Control','no-store');
 return tx(pool,async c=>{const l=await lockedListing(c,a.id,req.params.id,false);const v=(await c.query('SELECT id FROM listing_versions WHERE listing_id=$1 AND revision=$2',[l.id,l.current_revision])).rows[0];if(!v)return {items:[]};return {items:(await c.query('SELECT dl.document_version_id AS "documentVersionId",dl.purpose,dl.investor_visible AS "investorVisible",dv.mime_type AS "mimeType",dv.size_bytes::text AS "sizeBytes",dv.created_at AS "createdAt" FROM document_links dl JOIN document_versions dv ON dv.id=dl.document_version_id WHERE dl.listing_version_id=$1 ORDER BY dv.created_at DESC,dv.id DESC',[v.id])).rows}});
 });
 app.post<{Params:{id:string};Body:{version:number;documentVersionId:string;purpose:string;investorVisible:boolean}}>('/api/v1/me/listings/:id/documents',{schema:{security,params,body:body({version:int(1,2147483647),documentVersionId:uuid,purpose:{type:'string',enum:docPurposes},investorVisible:{type:'boolean'}},['version','documentVersionId','purpose','investorVisible'])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);const b=req.body;
 const result=await tx(pool,async c=>{try{return (await c.query('SELECT public.trade_link_listing_document($1,$2,$3,$4,$5,$6) result',[a.id,req.params.id,b.version,b.documentVersionId,b.purpose,b.investorVisible])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,'stale_listing');if(err.code==='22023')throw new ApiError(400,'invalid_document_purpose');if(err.code==='23514')throw new ApiError(422,'invalid_evidence');throw e}});
 return reply.code(201).send(result);
 });
 app.get<{Params:{id:string}}>('/api/v1/me/listings/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);return tx(pool,async c=>{customer(a);const l=await lockedListing(c,a.id,req.params.id,false);return detail(c,l)})});
 app.put<{Params:{id:string};Body:Plan}>('/api/v1/me/listings/:id/plan',{schema:{security,params,body:planSchema},bodyLimit:1024*1024},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);planTotals(req.body);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_save_listing_plan($1,$2,$3::jsonb) result',[a.id,req.params.id,JSON.stringify(req.body)])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,'stale_draft');if(['22023','22P02','23514','23505','23502'].includes(err.code??''))throw new ApiError(422,['same_country','invalid_country','invalid_category','invalid_rule','invalid_shipment_amount','missing_stage_tags','invalid_plan_totals','invalid_evidence','invalid_template_pin','template_pin_changed'].includes(err.message??'')?err.message!:'invalid_plan');throw e}});
 });
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/submit',{schema:{security,params,body:body({version:int(1,2147483647)},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_submit_listing_for_review($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='22023')throw new ApiError(400,'invalid_request');if(err.code==='23514'&&err.message==='insufficient_wallet_balance')throw new ApiError(422,'insufficient_wallet_balance');if(err.code==='P0001'&&err.message==='listing_workflow_unavailable')throw new ApiError(503,'listing_workflow_unavailable');if(['P0001','40001','23505','23514'].includes(err.code??''))throw new ApiError(409,'submission_rejected');throw e}});
 });
 app.get('/api/v1/staff/listings',{schema:{security,response:adminListingResponses.queue}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'listing.review');reply.header('Cache-Control','no-store');return {items:(await pool.query('SELECT public.staff_listing_shareholder_queue($1) item',[a.id])).rows.map(r=>r.item)}});
 app.get<{Params:{id:string}}>('/api/v1/staff/listings/:id',{schema:{security,response:adminRemainingResponses.listingDetail,params}},async(req,reply)=>{const a=await actor(req,pool,verify);staff(a,'listing.review');reply.header('Cache-Control','no-store');return tx(pool,async c=>{const l=await lockedListing(c,a.id,req.params.id,true);const d=await detail(c,l);if(l.status!=='in_review'){const q=await c.query('SELECT * FROM public.approved_shareholder_disclosure WHERE listing_version_id=$1',[l.approved_version_id]);return {...d,approvedShareholder:q.rows[0]??null}}const result=await c.query('SELECT public.staff_listing_shareholder_flags($1,$2) result',[a.id,l.id]);return {...d,shareholder:result.rows[0].result}})});
 // Public discovery exposes only live approved versions and nonidentifying financial fields.
 app.get<{Querystring:{q?:string;categoryId?:string;originCountryId?:string;destinationCountryId?:string;limit?:string;offset?:string}}>('/api/v1/listings',{schema:{security,querystring:body({q:str(100),categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)$'},offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)$'}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const eligible=await pool.query("SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)",[p]);if(!eligible.rowCount)throw new ApiError(403,'investor_required');
 const q=req.query,limit=Number(q.limit??100),offset=Number(q.offset??0);
 const r=await pool.query(`
   SELECT l.id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,
          v.funding_target_cents::text,v.expected_sale_cents::text,
          v.minimum_investment_cents::text,v.manager_capital_pct::text,
          v.investor_profit_pct::text,v.cycle_days,coalesce(pr.derived_stage,0) stage,
          coalesce(sd.shareholder_listing,false) shareholder_listing,
          coalesce(sd.deposit_waived,false) deposit_waived,sd.stand_in_cents,
          sd.stand_in_bps,sd.shareholder_share_bps,sd.reserve_share_bps
     FROM listings l
     JOIN listing_versions v ON v.id=l.approved_version_id
     LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id
     LEFT JOIN public.approved_shareholder_disclosure sd ON sd.listing_version_id=v.id
     LEFT JOIN product_categories category ON category.id=v.category_id AND category.is_active
     LEFT JOIN countries origin ON origin.id=v.origin_country_id AND origin.is_active
     LEFT JOIN countries destination ON destination.id=v.destination_country_id AND destination.is_active
    WHERE l.status='live'
      AND ($1::text IS NULL OR strpos(lower(v.name),lower($1))>0
        OR strpos(lower(category.name),lower($1))>0
        OR strpos(lower(origin.name),lower($1))>0
        OR strpos(lower(destination.name),lower($1))>0)
      AND ($2::uuid IS NULL OR v.category_id=$2)
      AND ($3::uuid IS NULL OR v.origin_country_id=$3)
      AND ($4::uuid IS NULL OR v.destination_country_id=$4)
    ORDER BY l.live_at DESC,l.id DESC OFFSET $5 LIMIT $6
 `,[q.q?.trim()||null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,offset,limit+1]);
 return {items:r.rows.slice(0,limit),hasMore:r.rows.length>limit};
 });
}
