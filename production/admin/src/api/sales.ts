import {request,requestBlob} from './client';
import {uuid} from './overrun';
const id=(s:string)=>{if(!uuid(s))throw Error('Invalid record ID');return s};
export type EvidenceKind='sale_invoice'|'sale_receipt'|'sale_shortfall'|'proceeds_evidence';
import type {paths} from './schema';
type ShipmentResponse=paths['/api/v1/shipments/{id}/sales']['get']['responses'][200]['content']['application/json'];
type ReceiptsResponse=paths['/api/v1/sales/{id}/receipts']['get']['responses'][200]['content']['application/json'];
type ShortfallsResponse=paths['/api/v1/sales/{id}/shortfalls']['get']['responses'][200]['content']['application/json'];
type CommandsResponse=paths['/api/v1/staff/sales/commands']['get']['responses'][200]['content']['application/json'];
export type Sale=NonNullable<ShipmentResponse['sale']>;
export type Receipt=ReceiptsResponse['items'][number];
export type Shortfall=ShortfallsResponse['items'][number];
export type Proceeds=paths['/api/v1/listings/{id}/proceeds-utilizations']['get']['responses'][200]['content']['application/json'];
export type Reservation=Proceeds['items'][number];
export type SourceReceipt=Proceeds['receipts'][number];
export type Reconciliation=paths['/api/v1/staff/listings/{id}/sales-summary']['get']['responses'][200]['content']['application/json'];
export type SalesCommand=CommandsResponse['items'][number];
export type SalesKind=SalesCommand['kind'];
// UI-authored command fields are deliberately narrower than historical JSON snapshots.
export type SalesPayload=Record<string,string|number>;
type AccessResponse=paths['/api/v1/staff/sales/command-access']['get']['responses'][200]['content']['application/json'];
type PrepareResponse=paths['/api/v1/staff/sales/commands']['post']['responses'][200]['content']['application/json'];
type RunResponse=paths['/api/v1/staff/sales/commands/{id}/run']['post']['responses'][200]['content']['application/json'];
type AbandonResponse=paths['/api/v1/staff/sales/commands/{id}/abandon']['post']['responses'][200]['content']['application/json'];
type AccountsResponse=paths['/api/v1/staff/sales/{id}/receiving-accounts']['get']['responses'][200]['content']['application/json'];
type ExceptionsResponse=paths['/api/v1/staff/sales/{id}/payment-exceptions']['get']['responses'][200]['content']['application/json'];
type ContextResponse=paths['/api/v1/staff/proceeds-utilizations/{id}/evidence-context']['get']['responses'][200]['content']['application/json'];
type UploadResponse=paths['/api/v1/shipments/{id}/sale-evidence']['post']['responses'][201]['content']['application/json'];
export const sales={
 access:(kind:SalesKind,targetId:string)=>request<AccessResponse>('GET','/api/v1/staff/sales/command-access?kind='+kind+'&targetId='+id(targetId)),
 prepare:(key:string,kind:SalesKind,targetId:string,payload:SalesPayload)=>request<PrepareResponse>('POST','/api/v1/staff/sales/commands',{key,kind,targetId,payload}),
 run:(commandId:string)=>request<RunResponse>('POST','/api/v1/staff/sales/commands/'+id(commandId)+'/run'),
 abandon:(commandId:string,version:number,reason:string)=>request<AbandonResponse>('POST','/api/v1/staff/sales/commands/'+id(commandId)+'/abandon',{version,reason}),
 commands:(offset=0)=>request<CommandsResponse>('GET','/api/v1/staff/sales/commands?offset='+offset),
 accounts:(sale:string)=>request<AccountsResponse>('GET','/api/v1/staff/sales/'+id(sale)+'/receiving-accounts'),
 exceptions:(sale:string,offset=0)=>request<ExceptionsResponse>('GET','/api/v1/staff/sales/'+id(sale)+'/payment-exceptions?offset='+offset),
 reservationContext:(reservation:string)=>request<ContextResponse>('GET','/api/v1/staff/proceeds-utilizations/'+id(reservation)+'/evidence-context'),
 evidence:(shipment:string,doc:string)=>requestBlob('/api/v1/shipments/'+id(shipment)+'/sale-evidence/'+id(doc)),

 shipment:(shipment:string)=>request<ShipmentResponse>('GET','/api/v1/shipments/'+id(shipment)+'/sales'),
 receipts:(sale:string,offset=0)=>request<ReceiptsResponse>('GET','/api/v1/sales/'+id(sale)+'/receipts?offset='+offset),
 shortfalls:(sale:string,offset=0)=>request<ShortfallsResponse>('GET','/api/v1/sales/'+id(sale)+'/shortfalls?offset='+offset),
 proceeds:(listing:string,offset=0)=>request<Proceeds>('GET','/api/v1/listings/'+id(listing)+'/proceeds-utilizations?offset='+offset),
 reconciliation:(listing:string)=>request<Reconciliation>('GET','/api/v1/staff/listings/'+id(listing)+'/sales-summary'),
 upload:(shipment:string,documentType:EvidenceKind,filename:string,mimeType:string,base64:string)=>request<UploadResponse>('POST','/api/v1/shipments/'+id(shipment)+'/sale-evidence',{documentType,filename,mimeType,base64}),
};
export const validCents=(s:string)=>/^[1-9][0-9]{0,11}$/.test(s)&&BigInt(s)<=100000000000n;
export const sourceEligible=(r:SourceReceipt,targetShipment:string,amount:string)=>uuid(targetShipment)&&r.shipment_id!==targetShipment&&validCents(amount)&&/^[0-9]+$/.test(r.available_cents)&&BigInt(amount)<=BigInt(r.available_cents);
