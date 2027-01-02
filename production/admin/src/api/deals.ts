// Opportunities, shipments, the escrow statement and the payout.
import {request} from './client';
import type {paths} from './schema';
type Json<T>=T extends {responses:{200:{content:{'application/json':infer R}}}}?R:never;
type Get<P extends keyof paths>=Json<paths[P]['get']>;
type Row<P extends keyof paths>=Get<P> extends {items:(infer R)[]}?R:never;
export type Opportunity=Row<'/api/v1/staff/opportunities'>;
export type ActiveDeal=Row<'/api/v1/staff/active-deals'>;
export type DealShipment=Row<'/api/v1/staff/shipments'>;
export type Deal=Get<'/api/v1/staff/deals/{id}'>;
export type EscrowEntry=Row<'/api/v1/staff/deals/{id}/escrow'>;
export type Payout=Get<'/api/v1/staff/deals/{id}/payout'>;
export type PayoutProposal=NonNullable<Payout['proposal']>;

function url(path:string,cursor:string|null,filters:Record<string,string|undefined>={}){
 const q=new URLSearchParams({limit:'50'});
 for(const [key,value] of Object.entries(filters))if(value)q.set(key,value);
 if(cursor)q.set('cursor',cursor);
 return path+'?'+q;
}
type Filters=Record<string,string|undefined>;
const deal=(id:string,rest='')=>`/api/v1/staff/deals/${encodeURIComponent(id)}${rest}`;
export const deals={
 opportunities:(cursor:string|null,filters:Filters)=>request<Get<'/api/v1/staff/opportunities'>>('GET',url('/api/v1/staff/opportunities',cursor,filters)),
 active:(cursor:string|null,filters:Filters)=>request<Get<'/api/v1/staff/active-deals'>>('GET',url('/api/v1/staff/active-deals',cursor,filters)),
 shipments:(cursor:string|null,filters:Filters)=>request<Get<'/api/v1/staff/shipments'>>('GET',url('/api/v1/staff/shipments',cursor,filters)),
 deal:(id:string)=>request<Deal>('GET',deal(id)),
 escrow:(id:string,cursor:string|null)=>request<Get<'/api/v1/staff/deals/{id}/escrow'>>('GET',url(deal(id,'/escrow'),cursor)),
 payout:(id:string)=>request<Payout>('GET',deal(id,'/payout')),
 proposePayout:(id:string,revision:number)=>request<unknown>('POST',deal(id,'/payout'),{revision}),
 decidePayout:(id:string,proposal:PayoutProposal,action:'approve'|'return',reason:string)=>
  request<unknown>('POST',deal(id,'/payout/decision'),{proposalId:proposal.id,candidateHash:proposal.candidateHash,action,reason}),
 payPayout:(id:string,proposalId:string)=>request<unknown>('POST',deal(id,'/payout/payment'),{proposalId}),
};

/** Owner, operations and finance see every deal; the server decides, this only hides what would be refused. */
export const isDealStaff=(cap?:{operations?:boolean;finance?:boolean})=>cap?.operations===true||cap?.finance===true;
