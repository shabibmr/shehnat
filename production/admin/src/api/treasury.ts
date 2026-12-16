import {request} from './client';
import type {paths} from './schema';
type Overdue=paths['/api/v1/staff/treasury/overdue']['get']['responses'][200]['content']['application/json'];
type Requests=paths['/api/v1/staff/treasury/requests']['get']['responses'][200]['content']['application/json'];
type Detail=paths['/api/v1/staff/treasury/requests/{id}']['get']['responses'][200]['content']['application/json'];
type Withdrawals=paths['/api/v1/staff/withdrawals']['get']['responses'][200]['content']['application/json'];
type Propose=paths['/api/v1/staff/treasury/requests']['post'];
type WithdrawDecision=paths['/api/v1/staff/withdrawals/{id}/decision']['post'];
type Review=paths['/api/v1/staff/treasury/requests/{id}/decision']['post'];
type Execute=paths['/api/v1/staff/treasury/requests/{id}/execute']['post'];
type Cancel=paths['/api/v1/staff/treasury/requests/{id}/cancel']['post'];
export type TreasuryDetail=Detail;
export type TreasuryRequest=Requests['items'][number];
export const treasury={
 review:(id:string,body:Review['requestBody']['content']['application/json'])=>request<Review['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/treasury/requests/${id}/decision`,body),
 execute:(id:string)=>request<Execute['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/treasury/requests/${id}/execute`),
 cancel:(id:string,body:Cancel['requestBody']['content']['application/json'])=>request<Cancel['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/treasury/requests/${id}/cancel`,body),
 overdue:()=>request<Overdue>('GET','/api/v1/staff/treasury/overdue'),
 requests:()=>request<Requests>('GET','/api/v1/staff/treasury/requests'),
 detail:(id:string)=>request<Detail>('GET',`/api/v1/staff/treasury/requests/${id}`),
 withdrawals:(offset:number)=>request<Withdrawals>('GET',`/api/v1/staff/withdrawals?offset=${offset}`),
 propose:(body:Propose['requestBody']['content']['application/json'])=>request<Propose['responses'][201]['content']['application/json']>('POST','/api/v1/staff/treasury/requests',body),
 withdrawalDecision:(id:string,body:WithdrawDecision['requestBody']['content']['application/json'])=>request<WithdrawDecision['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/withdrawals/${id}/decision`,body),
 withdrawalAudit:(id:string)=>request<paths['/api/v1/staff/withdrawals/{id}/approval-history']['get']['responses'][200]['content']['application/json']>('GET',`/api/v1/staff/withdrawals/${id}/approval-history`),
};
