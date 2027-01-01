// Cross-broker lists: opportunities, active deals and current shipments.
import {request} from './client';
import type {paths} from './schema';
import {flag,nullableText,optional,rows,text,time,total,uuid,whole} from './dealBrokers';
type Row<P extends keyof paths>=paths[P] extends {get:{responses:{200:{content:{'application/json':{items:(infer R)[]}}}}}}?R:never;
export type Opportunity=Row<'/api/v1/staff/opportunities'>;
export type ActiveDeal=Row<'/api/v1/staff/active-deals'>;
export type CurrentShipment=Row<'/api/v1/staff/shipments'>;
export interface OpportunityFilters{broker:string;q:string;status:string;categoryId:string;originCountryId:string;destinationCountryId:string}
export interface DealFilters{broker:string;funding:string}
export interface ShipmentFilters{broker:string;stage:string;lateOnly:string}

const listing={listingNumber:text,brokerId:uuid,brokerName:text,canOpen:flag};
export const decodeOpportunities=rows<Opportunity>({...listing,name:text,categoryId:uuid,originCountryId:uuid,destinationCountryId:uuid,status:text,
 fundingTargetCents:total,expectedSaleCents:total,cycleDays:whole,submittedAt:optional(time)});
export const decodeActiveDeals=rows<ActiveDeal>({...listing,name:text,status:text,targetCents:total,fundedCents:total,remainingCents:total,fundedPercent:whole,
 brokerCents:total,investorCents:total,treasuryCents:total,liveAt:optional(time)});
export const decodeShipments=rows<CurrentShipment>({...listing,shipmentNumber:whole,shipmentName:text,listingId:uuid,listingName:text,originCountryId:uuid,destinationCountryId:uuid,
 stageNo:whole,stageName:nullableText,currentStep:nullableText,plannedAt:optional(time),late:flag,awaitingVerification:whole,expensesAwaiting:whole,changesAwaiting:whole});

function url(path:string,cursor:string|null,filters:Record<string,string|undefined>){
 const q=new URLSearchParams({limit:'50'});
 for(const [key,value] of Object.entries(filters))if(value)q.set(key,value);
 if(cursor)q.set('cursor',cursor);
 return path+'?'+q;
}
const read=(path:string)=>request<unknown>('GET',path);
export async function opportunities(cursor:string|null,filters:Partial<OpportunityFilters>&{brokerId?:string}){return decodeOpportunities(await read(url('/api/v1/staff/opportunities',cursor,filters)));}
export async function activeDeals(cursor:string|null,filters:Partial<DealFilters>&{brokerId?:string}){return decodeActiveDeals(await read(url('/api/v1/staff/active-deals',cursor,filters)));}
export async function currentShipments(cursor:string|null,filters:Partial<ShipmentFilters>&{brokerId?:string}){return decodeShipments(await read(url('/api/v1/staff/shipments',cursor,filters)));}
