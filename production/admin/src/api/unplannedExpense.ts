import {request} from './client';
import type {paths} from './schema';
import {uuid} from './overrun';
import {usdToCents} from '../lib/format';
type Body=paths['/api/v1/shipments/{id}/expenses']['post']['requestBody']['content']['application/json'];
type ProposalBody=Omit<Body,'kind'|'stepId'>&{kind:'unplanned'};
export type ExpenseIntent={shipmentId:string;key:string;body:ProposalBody};
const obj=(v:unknown):v is Record<string,unknown>=>!!v&&typeof v==='object'&&!Array.isArray(v);
const id=(v:unknown):v is string=>typeof v==='string'&&uuid(v);
export function decodeExpenseIntent(v:unknown,shipmentId:string):ExpenseIntent{
 if(!obj(v)||!id(shipmentId)||v.shipmentId!==shipmentId||!id(v.key)||!obj(v.body))throw Error('Invalid saved expense');
 const b=v.body;
 if(b.kind!=='unplanned'||b.stepId!==undefined||!id(b.categoryId)||!id(b.documentVersionId)||typeof b.description!=='string'||!b.description||b.description!==b.description.trim()||b.description.length>1000||typeof b.amountCents!=='string'||!/^[1-9][0-9]{0,9}$/.test(b.amountCents)||BigInt(b.amountCents)>1000000000n)throw Error('Invalid unplanned expense');
 return {shipmentId,key:v.key,body:{kind:'unplanned',categoryId:b.categoryId,description:b.description,amountCents:b.amountCents,documentVersionId:b.documentVersionId}};
}
export function buildExpenseIntent(shipmentId:string,key:string,categoryId:string,description:string,amount:string,documentVersionId:string){
 return decodeExpenseIntent({shipmentId,key,body:{kind:'unplanned',categoryId:categoryId.trim(),description:description.trim(),amountCents:usdToCents(amount),documentVersionId:documentVersionId.trim()}},shipmentId);
}
export async function proposeUnplannedExpense(intent:ExpenseIntent){
 const x=decodeExpenseIntent(intent,intent.shipmentId);
 const result=await request<unknown>('POST',`/api/v1/shipments/${x.shipmentId}/expenses`,x.body,x.key);
 if(!obj(result)||!id(result.id)||typeof result.version!=='number'||!Number.isSafeInteger(result.version)||result.version<1||typeof result.status!=='string'||typeof result.replayed!=='boolean'||(!result.replayed&&(result.status!=='proposed'||result.version!==1)))throw Error('Unrecognized expense receipt; recover using the same key');
 return {id:result.id,version:result.version,status:result.status,replayed:result.replayed};
}
