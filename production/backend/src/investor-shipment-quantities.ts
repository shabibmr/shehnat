import type {Pool} from 'pg';
import {ApiError} from './auth.js';
import {tx} from './db.js';

const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const decimal=/^(?:0|[1-9][0-9]{0,11})(?:\.[0-9]{1,6})?$/;
const cents=/^[1-9][0-9]{0,9}$/;
export const invalidQuantityProjection='invalid investor shipment quantity projection';
const invalid=()=>new Error(invalidQuantityProjection);
function object(value:unknown):Record<string,unknown>{
 if(value===null||typeof value!=='object'||Array.isArray(value))throw invalid();
 return value as Record<string,unknown>;
}
function sameUuid(value:unknown,expected:string){
 return typeof value==='string'&&uuid.test(value)&&value.toLowerCase()===expected.toLowerCase();
}

type Item={quantity:string;unit:string};
type Shipment={number:number;items:Item[]};
type Projection={listingId:string;listingVersionId:string;currency:'USD';dealAmountCents:string;shipments:Shipment[]};

// Reuse the effective 065/143 authorization, then read the same approved or
// exact owned revision in one read-only snapshot. Existing 038 grants suffice
// in source; real restricted runtime still needs acceptance.
export async function readInvestorShipmentQuantities(pool:Pool,actorId:string,listingId:string,versionId?:string):Promise<Projection>{
 if(!uuid.test(actorId)||!uuid.test(listingId)||(versionId!==undefined&&!uuid.test(versionId)))throw new ApiError(400,'invalid_request');
 try{
  return await tx(pool,async c=>{
   const access=versionId===undefined
    ?await c.query('SELECT public.investor_listing_progress($1,$2) result',[actorId,listingId])
    :await c.query('SELECT public.investor_holding_progress($1,$2,$3) result',[actorId,listingId,versionId]);
   if(!access.rows[0]?.result)throw new ApiError(404,'not_found');
   const authorized=object(access.rows[0].result);
   if(!sameUuid(authorized.listingId,listingId)||(versionId!==undefined&&!sameUuid(authorized.listingVersionId,versionId)))throw invalid();
   const result=await c.query(`SELECT v.id::text AS "listingVersionId",v.funding_target_cents::text AS "dealAmountCents",
    coalesce((SELECT jsonb_agg(jsonb_build_object('number',sh.shipment_number,'items',
      coalesce((SELECT jsonb_agg(jsonb_build_object('quantity',i.quantity::text,'unit',i.unit) ORDER BY i.id)
      FROM public.shipment_items i WHERE i.shipment_id=sh.id),'[]'::jsonb)) ORDER BY sh.shipment_number)
      FROM public.shipments sh WHERE sh.listing_version_id=v.id),'[]'::jsonb) AS shipments
    FROM public.listings l JOIN public.listing_versions v ON v.listing_id=l.id
    AND v.id=coalesce($2::uuid,l.approved_version_id) WHERE l.id=$1`,[listingId,versionId??null]);
   if(result.rows.length!==1)throw invalid();
   const row=object(result.rows[0]);
   const selected=row.listingVersionId,amount=row.dealAmountCents;
   if(typeof selected!=='string'||!uuid.test(selected)||(versionId!==undefined&&!sameUuid(selected,versionId))||
    typeof amount!=='string'||!cents.test(amount)||amount!==authorized.expectedCostCents||
    BigInt(amount)<100000n||BigInt(amount)>1000000000n||!Array.isArray(row.shipments)||row.shipments.length>20||
    (authorized.listingVersionId!=null&&!sameUuid(selected,authorized.listingVersionId as string)))throw invalid();
   let previous=0;
   const shipments:Shipment[]=row.shipments.map((value:unknown)=>{
    const sh=object(value),number=sh.number;
    if(typeof number!=='number'||!Number.isSafeInteger(number)||number<=previous||!Array.isArray(sh.items)||sh.items.length>100)throw invalid();
    previous=number;
    const items:Item[]=sh.items.map((value:unknown)=>{
     const item=object(value),quantity=item.quantity,unit=item.unit;
     if(typeof quantity!=='string'||!decimal.test(quantity)||BigInt(quantity.replace('.',''))<=0n||
      typeof unit!=='string'||unit.trim().length===0||Array.from(unit).length>40)throw invalid();
     return {quantity,unit};
    });
    return {number,items};
   });
   return {listingId:listingId.toLowerCase(),listingVersionId:selected,currency:'USD',dealAmountCents:amount,shipments};
  },{readOnlySnapshot:true});
 }catch(e){
  const code=(e as {code?:string}).code;
  if(code==='P0002')throw new ApiError(404,'not_found');
  if(code==='42501')throw new ApiError(403,'forbidden');
  throw e;
 }
}
