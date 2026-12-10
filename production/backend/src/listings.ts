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
async function manager(c:PoolClient,p:string,a:string){
 const r=await c.query(`SELECT p.id FROM parties p JOIN users u ON u.id=p.user_id JOIN manager_profiles m ON m.party_id=p.id JOIN party_roles pr ON pr.party_id=p.id AND pr.role_code='manager' AND pr.status='active' WHERE p.id=$1 AND u.id=$2 AND u.status='active' AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('listing_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL) FOR UPDATE OF p`,[p,a]);
 if(!r.rowCount)throw new ApiError(403,'manager_required');
}
async function detail(c:PoolClient,l:any){
 const v=(await c.query('SELECT * FROM listing_versions WHERE listing_id=$1 AND revision=$2',[l.id,l.current_revision])).rows[0];
 if(!v)return {listing:l,plan:null};
 const shipments=(await c.query('SELECT * FROM shipments WHERE listing_version_id=$1 ORDER BY shipment_number',[v.id])).rows;
 for(const sh of shipments){sh.items=(await c.query('SELECT * FROM shipment_items WHERE shipment_id=$1 ORDER BY id',[sh.id])).rows;sh.steps=(await c.query('SELECT st.*,s.stage_no FROM shipment_steps st LEFT JOIN shipment_stages s ON s.id=st.stage_id WHERE shipment_id=$1 ORDER BY sequence_no',[sh.id])).rows;for(const st of sh.steps)st.requirements=(await c.query('SELECT document_type,required FROM shipment_step_requirements WHERE step_id=$1 ORDER BY document_type',[st.id])).rows;}
 return {listing:l,plan:v,shipments,parties:(await c.query('SELECT role_code,counterparty_name,country_id FROM listing_parties WHERE listing_version_id=$1 ORDER BY role_code',[v.id])).rows,evidence:(await c.query('SELECT document_version_id,purpose FROM document_links WHERE listing_version_id=$1',[v.id])).rows,totals:(await c.query('SELECT * FROM listing_plan_totals WHERE listing_version_id=$1',[v.id])).rows[0]};
}
export function registerListings(app:FastifyInstance,pool:Pool,verify:Verify){
 app.get('/api/v1/meta/listing-options', {schema:{security}},async req=>{const a=await actor(req,pool,verify);customer(a);return {stages:(await pool.query('SELECT stage_no,code,name FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5 ORDER BY stage_no')).rows,rules:(await pool.query("SELECT id,code,revision,status FROM financial_rule_versions WHERE code='listing_settlement' AND status IN ('draft','approved') ORDER BY revision DESC")).rows}});
 app.post('/api/v1/me/listings',{schema:{security}},async(req,reply)=>{const a=await actor(req,pool,verify);permission(a,'listing.create');const p=customer(a);return tx(pool,async c=>{await manager(c,p,a.id);const l=(await c.query("INSERT INTO listings(manager_party_id,listing_number,created_by) VALUES($1,uuidv7()::text,$2) RETURNING id,listing_number,status,version",[p,a.id])).rows[0];await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','listing.create','listing',$2)",[a.id,l.id]);return reply.code(201).send(l)})});
 app.get('/api/v1/me/listings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);return {items:(await pool.query('SELECT l.id,l.listing_number,l.status,l.current_revision,l.version,v.name,v.funding_target_cents FROM listings l LEFT JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision WHERE l.manager_party_id=$1 ORDER BY l.created_at DESC LIMIT 100',[customer(a)])).rows}});
 app.get<{Params:{id:string}}>('/api/v1/me/listings/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);return tx(pool,async c=>{const l=(await c.query('SELECT * FROM listings WHERE id=$1 AND manager_party_id=$2 FOR SHARE',[req.params.id,customer(a)])).rows[0];if(!l)throw new ApiError(404,'not_found');return detail(c,l)})});
 app.put<{Params:{id:string};Body:Plan}>('/api/v1/me/listings/:id/plan',{schema:{security,params,body:planSchema},bodyLimit:1024*1024},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');const p=customer(a),b=req.body,t=planTotals(b);
 return tx(pool,async c=>{
 await manager(c,p,a.id);const l=(await c.query('SELECT * FROM listings WHERE id=$1 AND manager_party_id=$2 FOR UPDATE',[req.params.id,p])).rows[0];
 if(!l)throw new ApiError(404,'not_found');if(l.status!=='draft'||l.version!==b.version)throw new ApiError(409,'stale_draft');
 if(b.originCountryId===b.destinationCountryId)throw new ApiError(422,'same_country');
 const countries=await c.query('SELECT id FROM countries WHERE id=ANY($1::uuid[]) AND is_active',[[b.originCountryId,b.destinationCountryId,b.buyerCountryId]]);
 if(countries.rowCount!==new Set([b.originCountryId,b.destinationCountryId,b.buyerCountryId]).size)throw new ApiError(422,'invalid_country');
 if(!(await c.query('SELECT id FROM product_categories WHERE id=$1 AND is_active',[b.categoryId])).rowCount)throw new ApiError(422,'invalid_category');
 if(!(await c.query("SELECT id FROM financial_rule_versions WHERE id=$1 AND code='listing_settlement' AND status IN ('draft','approved')",[b.financialRuleVersionId])).rowCount)throw new ApiError(422,'invalid_rule');
 const rev=l.current_revision+1;
 const v=(await c.query(`INSERT INTO listing_versions(listing_id,revision,name,category_id,origin_country_id,destination_country_id,manager_capital_pct,investor_profit_pct,minimum_investment_cents,funding_target_cents,expected_sale_cents,cycle_days,financial_rule_version_id,terms_snapshot,created_by) VALUES($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,$12,$13,$14,$15) RETURNING id`,[l.id,rev,b.name,b.categoryId,b.originCountryId,b.destinationCountryId,b.managerCapitalPct,b.investorProfitPct,b.minimumInvestmentCents,t.target,t.sale,t.cycle,b.financialRuleVersionId,JSON.stringify({source:'manager_draft',planVersion:1}),a.id])).rows[0].id;
 await c.query('UPDATE listings SET current_revision=$1,version=version+1 WHERE id=$2',[rev,l.id]);
 await c.query("INSERT INTO listing_parties(listing_version_id,role_code,party_id) VALUES($1,'manager',$2)",[v,p]);
 await c.query("INSERT INTO listing_parties(listing_version_id,role_code,counterparty_name,country_id) VALUES($1,'buyer',$2,$3)",[v,b.buyerName,b.buyerCountryId]);
 const stageRows=(await c.query('SELECT id,stage_no FROM shipment_stages WHERE stage_no BETWEEN 1 AND 5')).rows;
 const stages=new Map(stageRows.map(s=>[s.stage_no,s.id]));
 for(const [i,sh] of b.shipments.entries()){
 const sid=(await c.query('INSERT INTO shipments(listing_version_id,shipment_number,name,planned_start_days,expected_goods_cost_cents,expected_sale_cents,container_description) VALUES($1,$2,$3,$4,$5,$6,$7) RETURNING id',[v,i+1,sh.name,sh.startDays,sh.goodsCostCents,sh.saleCents,sh.containerDescription??null])).rows[0].id;
 for(const item of sh.items)await c.query('INSERT INTO shipment_items(shipment_id,description,quantity,unit) VALUES($1,$2,$3,$4)',[sid,item.description,item.quantity,item.unit]);
 for(const [j,st] of sh.steps.entries()){
 const id=(await c.query('INSERT INTO shipment_steps(shipment_id,sequence_no,name,owner_kind,planned_duration_days,planned_cost_cents,stage_id,verification_required) VALUES($1,$2,$3,$4,$5,$6,$7,$8) RETURNING id',[sid,j+1,st.name,st.ownerKind,st.durationDays,st.costCents,st.stageNo?stages.get(st.stageNo):null,st.verificationRequired])).rows[0].id;
 for(const type of st.requiredDocuments)await c.query('INSERT INTO shipment_step_requirements(step_id,document_type) VALUES($1,$2)',[id,type]);
 }
 }
 for(const doc of b.documentVersionIds)await c.query("INSERT INTO document_links(document_version_id,listing_version_id,purpose,linked_by) VALUES($1,$2,'listing_evidence',$3)",[doc,v,a.id]);
 await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id,details) VALUES($1,'user','listing.plan_saved','listing',$2,$3)",[a.id,l.id,JSON.stringify({revision:rev})]);
 return {id:l.id,revision:rev,version:l.version+1,totals:t};
 });
 });
 app.post<{Params:{id:string};Body:{version:number}}>('/api/v1/me/listings/:id/submit',{schema:{security,params,body:body({version:int(1,2147483647)},['version'])}},async req=>{
 const a=await actor(req,pool,verify);permission(a,'listing.create');customer(a);
 return tx(pool,async c=>{try{const r=await c.query('SELECT public.trade_submit_draft($1,$2,$3) AS version',[req.params.id,a.id,req.body.version]);const l=(await c.query('SELECT v.id FROM listings l JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision WHERE l.id=$1',[req.params.id])).rows[0];
 const w=(await c.query("SELECT w.id,s.id step_id FROM approval_workflows w JOIN LATERAL(SELECT id FROM approval_workflow_steps WHERE workflow_id=w.id ORDER BY sequence_no LIMIT 1)s ON true WHERE w.code='listing_review' AND w.status='published' FOR SHARE OF w")).rows[0];if(!w)throw new ApiError(503,'listing_workflow_unavailable');
 const sub=(await c.query("INSERT INTO approval_subjects(subject_type,listing_version_id) VALUES('listing_review',$1) RETURNING id",[l.id])).rows[0].id;
 const review=(await c.query("INSERT INTO approval_requests(subject_id,subject_type,workflow_id,requested_by,current_step_id) VALUES($1,'listing_review',$2,$3,$4) RETURNING id,status,version",[sub,w.id,a.id,w.step_id])).rows[0];
 return {status:'in_review',version:r.rows[0].version,approvalRequestId:review.id,approvalPendingIntegration:false}}catch(e){if((e as {code?:string}).code==='P0001')throw new ApiError(409,'submission_rejected');throw e}});
 });
 app.get('/api/v1/staff/listings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);staff(a,'listing.review');return {items:(await pool.query("SELECT l.id,l.listing_number,l.status,l.version,v.name,v.funding_target_cents,v.expected_sale_cents,v.cycle_days FROM listings l JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN approval_subjects sub ON sub.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=sub.id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE l.status='in_review' AND r.status='pending' AND common_can_review($1,r.current_step_id) AND (r.assigned_to IS NULL OR r.assigned_to=$1 OR (common_is_owner($1) AND s.allow_owner_override)) ORDER BY l.created_at LIMIT 100",[a.id])).rows}});
 app.get<{Params:{id:string}}>('/api/v1/staff/listings/:id',{schema:{security,params}},async req=>{const a=await actor(req,pool,verify);staff(a,'listing.review');return tx(pool,async c=>{const l=(await c.query("SELECT l.* FROM listings l JOIN listing_versions v ON v.listing_id=l.id AND v.revision=l.current_revision JOIN approval_subjects sub ON sub.listing_version_id=v.id JOIN approval_requests r ON r.subject_id=sub.id JOIN approval_workflow_steps s ON s.id=r.current_step_id WHERE l.id=$1 AND l.status='in_review' AND r.status='pending' AND common_can_review($2,r.current_step_id) AND (r.assigned_to=$2 OR (common_is_owner($2) AND s.allow_owner_override)) FOR SHARE OF l,r",[req.params.id,a.id])).rows[0];if(!l)throw new ApiError(404,'not_found');await c.query("INSERT INTO audit_logs(actor_id,actor_kind,action,entity_type,entity_id) VALUES($1,'user','listing.review_view','listing',$2)",[a.id,l.id]);return detail(c,l)})});
 // Public discovery exposes only live approved versions and nonidentifying financial fields.
 app.get('/api/v1/listings',{schema:{security}},async req=>{const a=await actor(req,pool,verify);const p=customer(a);const eligible=await pool.query("SELECT 1 FROM parties p JOIN party_roles r ON r.party_id=p.id AND r.role_code='investor' AND r.status='active' WHERE p.id=$1 AND p.status='active' AND p.kyc_status='approved' AND NOT EXISTS(SELECT 1 FROM party_restrictions x WHERE x.party_id=p.id AND x.restriction_type IN ('investment_block','account_suspension') AND x.effective_from<=now() AND (x.effective_to IS NULL OR x.effective_to>now()) AND x.released_at IS NULL)",[p]);if(!eligible.rowCount)throw new ApiError(403,'investor_required');
 return {items:(await pool.query("SELECT l.id,v.name,v.category_id,v.origin_country_id,v.destination_country_id,v.funding_target_cents,v.expected_sale_cents,v.minimum_investment_cents,v.manager_capital_pct,v.investor_profit_pct,v.cycle_days,coalesce(pr.derived_stage,0) stage FROM listings l JOIN listing_versions v ON v.id=l.approved_version_id LEFT JOIN listing_progress pr ON pr.listing_version_id=v.id WHERE l.status='live' ORDER BY l.live_at DESC LIMIT 100")).rows}});
}
