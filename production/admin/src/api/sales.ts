import {request,requestBlob} from './client';
import {uuid} from './overrun';
const id=(s:string)=>{if(!uuid(s))throw Error('Invalid record ID');return s};
export type EvidenceKind='sale_invoice'|'sale_receipt'|'sale_shortfall'|'proceeds_evidence';
export interface Sale {id:string;status:string;version:number;invoiceReference:string;invoiceDate:string;evidenceVersionId:string;invoiceAmountCents:string;receivedCents:string;approvedShortfallCents:string;outstandingCents:string;collectionStatus:string}
export interface Receipt {id:string;status:string;version:number;amount_cents:string;posted_receipt_id:string|null;external_reference:string|null;evidence_version_id:string|null}
export interface Shortfall {id:string;status:string;amount_cents:string;receipt_snapshot_cents:string;sale_version:number;reason:string|null;evidence_version_id:string|null}
export interface Reservation {id:string;receipt_id:string;target_expense_id:string;amount_cents:string;status:string;version:number;reason:string;evidence_version_id:string;expense_payment_id:string|null}
export interface SourceReceipt {id:string;shipment_id:string;amount_cents:string;reserved_cents:string;consumed_cents:string;available_cents:string}
export interface Proceeds {listingId:string;receivedCents:string;reservedCents:string;consumedCents:string;availableCents:string;expectedEscrowCents:string;actualEscrowCents:string|null;capitalCommittedCents:string;reconciliationStatus:string;items:Reservation[];receipts:SourceReceipt[];hasMore:boolean;receiptsHasMore:boolean;executionEnabled:boolean}
export interface Reconciliation {listingId:string;capitalCents:string;refundCents:string;receivedCents:string;paidExpenseCents:string;expectedEscrowCents:string;actualEscrowCents:string|null;reconciliationStatus:string;shipments:{shipmentId:string;operationalStage:number;collection:unknown}[];preconditionsSatisfied:boolean;blockers:string[];settlementAuthorized:false}
export interface Paged<T>{items:T[];hasMore:boolean}
export type SalesKind='invoice'|'invoice_confirm'|'invoice_return'|'invoice_resubmit'|'receipt'|'receipt_correct'|'receipt_decision'|'shortfall'|'shortfall_decision'|'reservation'|'reservation_decision';
export type SalesPayload=Record<string,string|number>;
export interface SalesCommand {id:string;kind:SalesKind;target_id:string;payload:SalesPayload;version:number;outcome:Record<string,unknown>|null}
export const sales={
 access:(kind:SalesKind,targetId:string)=>request<{allowed:boolean}>('GET','/api/v1/staff/sales/command-access?kind='+kind+'&targetId='+id(targetId)),
 prepare:(key:string,kind:SalesKind,targetId:string,payload:SalesPayload)=>request<{id:string}>('POST','/api/v1/staff/sales/commands',{key,kind,targetId,payload}),
 run:(commandId:string)=>request<Record<string,unknown>>('POST','/api/v1/staff/sales/commands/'+id(commandId)+'/run'),
 abandon:(commandId:string,version:number,reason:string)=>request<Record<string,unknown>>('POST','/api/v1/staff/sales/commands/'+id(commandId)+'/abandon',{version,reason}),
 commands:(offset=0)=>request<Paged<SalesCommand>>('GET','/api/v1/staff/sales/commands?offset='+offset),
 accounts:(sale:string)=>request<{items:{accountRef:string}[]}>('GET','/api/v1/staff/sales/'+id(sale)+'/receiving-accounts'),
 exceptions:(sale:string,offset=0)=>request<Paged<{request_id:string;observed_amount_cents:string;remaining_cents:string;excess_cents:string;independently_verified:boolean;reconciliation_status:string;evidence_version_id:string}>>('GET','/api/v1/staff/sales/'+id(sale)+'/payment-exceptions?offset='+offset),
 reservationContext:(reservation:string)=>request<{shipmentId:string;documentVersionId:string}>('GET','/api/v1/staff/proceeds-utilizations/'+id(reservation)+'/evidence-context'),
 evidence:(shipment:string,doc:string)=>requestBlob('/api/v1/shipments/'+id(shipment)+'/sale-evidence/'+id(doc)),

 shipment:(shipment:string)=>request<{shipmentId:string;operationalStage:number;sale:Sale|null;executionEnabled:boolean}>('GET','/api/v1/shipments/'+id(shipment)+'/sales'),
 receipts:(sale:string,offset=0)=>request<Paged<Receipt>>('GET','/api/v1/sales/'+id(sale)+'/receipts?offset='+offset),
 shortfalls:(sale:string,offset=0)=>request<Paged<Shortfall>>('GET','/api/v1/sales/'+id(sale)+'/shortfalls?offset='+offset),
 proceeds:(listing:string,offset=0)=>request<Proceeds>('GET','/api/v1/listings/'+id(listing)+'/proceeds-utilizations?offset='+offset),
 reconciliation:(listing:string)=>request<Reconciliation>('GET','/api/v1/staff/listings/'+id(listing)+'/sales-summary'),
 upload:(shipment:string,documentType:EvidenceKind,filename:string,mimeType:string,base64:string)=>request<{documentVersionId:string;scanStatus:string}>('POST','/api/v1/shipments/'+id(shipment)+'/sale-evidence',{documentType,filename,mimeType,base64}),
};
export const validCents=(s:string)=>/^[1-9][0-9]{0,11}$/.test(s)&&BigInt(s)<=100000000000n;
export const sourceEligible=(r:SourceReceipt,targetShipment:string,amount:string)=>uuid(targetShipment)&&r.shipment_id!==targetShipment&&validCents(amount)&&/^[0-9]+$/.test(r.available_cents)&&BigInt(amount)<=BigInt(r.available_cents);
