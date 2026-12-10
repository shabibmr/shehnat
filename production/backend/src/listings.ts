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
interface Step{name:string;ownerKind:string;durationDays:number;costCents:string;stageNo?:number;verificationRequired:boolean;requiredDocuments:string[]}
interface Item{description:string;quantity:string;unit:string}
interface Shipment{name:string;startDays:number;goodsCostCents:string;saleCents:string;containerDescription?:string;items:Item[];steps:Step[]}
interface Plan{version:number;name:string;categoryId:string;originCountryId:string;destinationCountryId:string;managerCapitalPct:number;investorProfitPct:number;minimumInvestmentCents:string;financialRuleVersionId:string;buyerName:string;buyerCountryId:string;shipments:Shipment[];documentVersionIds:string[]}
const stepSchema=body({name:str(200),ownerKind:{type:'string',enum:['manager','operations']},durationDays:int(0,365),costCents:cents,stageNo:int(1,5),verificationRequired:{type:'boolean'},requiredDocuments:{...arr(str(100),0,20),uniqueItems:true}},['name','ownerKind','durationDays','costCents','verificationRequired','requiredDocuments']);
const itemSchema=body({description:str(300),quantity:{type:'string',pattern:'^[0-9]{1,12}(\\.[0-9]{1,6})?$'},unit:str(40)},['description','quantity','unit']);
const shipmentSchema=body({name:str(200),startDays:int(0,365),goodsCostCents:cents,saleCents:cents,containerDescription:str(200),items:arr(itemSchema,1,100),steps:arr(stepSchema,5,100)},['name','startDays','goodsCostCents','saleCents','items','steps']);
const planSchema=body({version:int(1,2147483647),name:str(200),categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,managerCapitalPct:int(20,90),investorProfitPct:int(40,95),minimumInvestmentCents:cents,financialRuleVersionId:uuid,buyerName:str(200),buyerCountryId:uuid,shipments:arr(shipmentSchema,1,20),documentVersionIds:{...arr(uuid,0,20),uniqueItems:true}},['version','name','categoryId','originCountryId','destinationCountryId','managerCapitalPct','investorProfitPct','minimumInvestmentCents','financialRuleVersionId','buyerName','buyerCountryId','shipments','documentVersionIds']);
export function planTotals(plan:Pick<Plan,'shipments'|'minimumInvestmentCents'>){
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
 return {listing:l,plan:v,shipments,parties:(await c.query('SELECT role_code,counterparty_name,country_id FROM listing_parties WHERE listing_version_id=$1 ORDER BY role_code',[v.id])).rows,evidence:(await c.query('SELECT document_version_id,purpose FROM document_links WHERE listing_version_id=$1',[v.id])).rows,totals:(await c.query('SELECT * FROM listing_plan_totals WHERE listing_version_id=$1',[v.id])).rows[0]};
}
export function registerListings(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/meta/listing-options', {schema:{security}},async req=>{const a=await actor(req,pool,verify);customer(a);return {stages:(await pool.query('SELECT stage_no,code,name FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5 ORDER BY stage_no')).rows,rules:(await pool.query("SELECT id,code,revision,status FROM financial_rule_versions WHERE code='listing_settlement' AND status IN ('draft','approved') ORDER BY revision DESC")).rows}});
 app.post('/api/v1/me/listings',{schema:{security}},async(req,reply)=>{const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);return tx(pool,async c=>{try{const r=await c.query('SELECT public.trade_create_listing_draft($1) result',[a.id]);return reply.code(201).send(r.rows[0].result)}catch(e){if((e as {code?:string}).code==='42501')throw new ApiError(403,'manager_required');throw e}})});
 app.get('/api/v1/me/listings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);return {items:(await pool.query('SELECT l.id,l.listing_number,l.status,l.current_revision,l.version,v.name,v.funding_target_cents FROM listings l LEFT JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision WHERE l.manager_party_id=$1 ORDER BY l.created_at DESC LIMIT 100',[customer(a)])).rows}});
 app.get<{Params:{id:string}}>('/api/v1/me/listings/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);return tx(pool,async c=>{customer(a);const l=await lockedListing(c,a.id,req.params.id,false);return detail(c,l)})});
 app.put<{Params:{id:string};Body:Plan}>('/api/v1/me/listings/:id/plan',{schema:{security,params,body:planSchema},bodyLimit:1024*1024},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);planTotals(req.body);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_save_listing_plan($1,$2,$3::jsonb) result',[a.id,req.params.id,JSON.stringify(req.body)])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='40001')throw new ApiError(409,'stale_draft');if(['22023','22P02','23514','23505','23502'].includes(err.code??''))throw new ApiError(422,['same_country','invalid_country','invalid_category','invalid_rule','invalid_shipment_amount','missing_stage_tags','invalid_plan_totals','invalid_evidence'].includes(err.message??'')?err.message!:'invalid_plan');throw e}});
 });
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/submit',{schema:{security,params,body:body({version:int(1,2147483647)},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{return (await c.query('SELECT public.trade_submit_listing_for_review($1,$2,$3) result',[a.id,req.params.id,req.body.version])).rows[0].result}catch(e){const err=e as {code?:string;message?:string};if(err.code==='42501')throw new ApiError(403,'manager_required');if(err.code==='P0002')throw new ApiError(404,'not_found');if(err.code==='22023')throw new ApiError(400,'invalid_request');if(err.code==='P0001'&&err.message==='listing_workflow_unavailable')throw new ApiError(503,'listing_workflow_unavailable');if(['P0001','40001','23505','23514'].includes(err.code??''))throw new ApiError(409,'submission_rejected');throw e}});
 });
 app.get('/api/v1/staff/listings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);staff(a,'listing.review');return {items:(await pool.query("SELECT l.id,l.listing_number,l.status,l.version,v.name,v.funding_target_cents,v.expected_sale_cents,v.cycle_days FROM listings l JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN approval_subjects sub ON sub.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=sub.id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE l.status='in_review' AND r.status='pending' AND common_can_review($1,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=$1 OR (common_is_owner($1) AND s.allow_owner_override)) ORDER BY l.created_at LIMIT 100",[a.id])).rows}});
 app.get<{Params:{id:string}}>('/api/v1/staff/listings/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);staff(a,'listing.review');return tx(pool,async c=>{const l=await lockedListing(c,a.id,req.params.id,true);return detail(c,l)})});
 // Public discovery exposes only live approved versions and nonidentifying financial fields.
 app.get<{Querystring:{q?:string;categoryId?:string;originCountryId?:string;destinationCountryId?:string;limit?:string;offset?:string}}>('/api/v1/listings',{schema:{security,querystring:body({q:str(100),categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,limit:{type:'string',pattern:'^(?:[1-9]|[1-9][0-9]|100)},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const eligible=await pool.query("SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)",[p]);if(!eligible.rowCount)throw new ApiError(403,'investor_required');
 const q=req.query,limit=Number(q.limit??100),offset=Number(q.offset??0);
 const r=await pool.query("SELECT l.id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,v.funding_target_cents::text,v.expected_sale_cents::text,v.minimum_investment_cents::text,v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,coalesce(pr.derived_stage,0) stage FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id WHERE l.status='live' AND ($1::text IS NULL OR strpos(lower(v.name),lower($1))>0) AND ($2::uuid IS NULL OR v.category_id=$2) AND ($3::uuid IS NULL OR v.origin_country_id=$3) AND ($4::uuid IS NULL OR v.destination_country_id=$4) ORDER BY l.live_at DESC,l.id DESC OFFSET $5 LIMIT $6",[q.q?.trim()||null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,offset,limit+1]);
 return {items:r.rows.slice(0,limit),hasMore:r.rows.length>limit};
 });
}
},offset:{type:'string',pattern:'^(?:0|[1-9][0-9]{0,4}|100000)},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const eligible=await pool.query("SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)",[p]);if(!eligible.rowCount)throw new ApiError(403,'investor_required');
 const q=req.query,limit=q.limit??100,offset=q.offset??0;
 const r=await pool.query("SELECT l.id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,v.funding_target_cents::text,v.expected_sale_cents::text,v.minimum_investment_cents::text,v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,coalesce(pr.derived_stage,0) stage FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id WHERE l.status='live' AND ($1::text IS NULL OR strpos(lower(v.name),lower($1))>0) AND ($2::uuid IS NULL OR v.category_id=$2) AND ($3::uuid IS NULL OR v.origin_country_id=$3) AND ($4::uuid IS NULL OR v.destination_country_id=$4) ORDER BY l.live_at DESC,l.id DESC OFFSET $5 LIMIT $6",[q.q?.trim()||null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,offset,limit+1]);
 return {items:r.rows.slice(0,limit),hasMore:r.rows.length>limit};
 });
}
}},[])}},async(req,reply)=>{
 const a=await actor(req,pool,verify);const p=customer(a);reply.header('Cache-Control','no-store');
 const eligible=await pool.query("SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)",[p]);if(!eligible.rowCount)throw new ApiError(403,'investor_required');
 const q=req.query,limit=q.limit??100,offset=q.offset??0;
 const r=await pool.query("SELECT l.id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,v.funding_target_cents::text,v.expected_sale_cents::text,v.minimum_investment_cents::text,v.manager_capital_pct::text,v.investor_profit_pct::text,v.cycle_days,coalesce(pr.derived_stage,0) stage FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id WHERE l.status='live' AND ($1::text IS NULL OR strpos(lower(v.name),lower($1))>0) AND ($2::uuid IS NULL OR v.category_id=$2) AND ($3::uuid IS NULL OR v.origin_country_id=$3) AND ($4::uuid IS NULL OR v.destination_country_id=$4) ORDER BY l.live_at DESC,l.id DESC OFFSET $5 LIMIT $6",[q.q?.trim()||null,q.categoryId??null,q.originCountryId??null,q.destinationCountryId??null,offset,limit+1]);
 return {items:r.rows.slice(0,limit),hasMore:r.rows.length>limit};
 });
}
