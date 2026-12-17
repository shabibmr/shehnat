import type {FastifyInstance} from 'fastify';
import type {Pool} from 'pg';
import {actor,ApiError,type Verify} from './auth.js';
import {tx} from './db.js';
import {shipmentResponses} from './shipment-response-contracts.js';
import {registerStepOperations} from './step-operations.js';
const uuid={type:'string',pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},security=[{bearerAuth:[]}],params={type:'object',required:['id'],properties:{id:uuid}};
function fail(e:unknown):never{const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'forbidden');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='55000')throw new ApiError(503,'shipment_execution_disabled');if(code==='22023'||code==='22P02')throw new ApiError(400,'invalid_request');if(['P0001','40001','23505','40P01','55P03'].includes(code??''))throw new ApiError(409,'shipment_command_rejected');throw e}
export function registerShipmentExecution(app:FastifyInstance,pool:Pool,verify:Verify){
 registerStepOperations(app,pool,verify);
 app.get<{Params:{id:string}}>('/api/v1/shipments/:id/execution',{schema:{security,params,response:shipmentResponses.executionRead}},async(req,reply)=>{const a=await actor(req,pool,verify);reply.header('Cache-Control','no-store');try{return (await pool.query('SELECT public.shipment_execution_read($1,$2) result',[a.id,req.params.id])).rows[0].result}catch(e){fail(e)}});
 app.post<{Params:{id:string};Body:{version:number;action:string;stepId?:string;evidence?:{documentType:string;documentVersionId:string}[]}}>('/api/v1/shipments/:id/execution',{schema:{security,params,response:shipmentResponses.executionCommand,body:{type:'object',additionalProperties:false,required:['version','action'],properties:{version:{type:'integer',minimum:0},action:{type:'string',enum:['activate','start','complete','verify']},stepId:uuid,evidence:{type:'array',maxItems:30,items:{type:'object',additionalProperties:false,required:['documentType','documentVersionId'],properties:{documentType:{type:'string',minLength:1,maxLength:100},documentVersionId:uuid}}}}}}},async req=>{const a=await actor(req,pool,verify);const b=req.body;if((b.action==='activate')===Boolean(b.stepId))throw new ApiError(400,'invalid_request');return tx(pool,async c=>{try{return (await c.query('SELECT public.shipment_execute($1,$2,$3,$4,$5,$6::jsonb) result',[a.id,req.params.id,b.stepId??null,b.version,b.action,JSON.stringify(b.evidence??[])])).rows[0].result}catch(e){fail(e)}})});
}
