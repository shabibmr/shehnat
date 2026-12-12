import {request} from './client';
import type {paths} from './schema';
type Overdue=paths['/api/v1/staff/treasury/overdue']['get']['responses'][200]['content']['application/json'];
type Requests=paths['/api/v1/staff/treasury/requests']['get']['responses'][200]['content']['application/json'];
type Detail=paths['/api/v1/staff/treasury/requests/{id}']['get']['responses'][200]['content']['application/json'];
type Withdrawals=paths['/api/v1/staff/withdrawals']['get']['responses'][200]['content']['application/json'];
type Propose=paths['/api/v1/staff/treasury/requests']['post'];
type WithdrawDecision=paths['/api/v1/staff/withdrawals/{id}/decision']['post'];
export const treasury={
 overdue:()=>request<Overdue>('GET','/api/v1/staff/treasury/overdue'),
 requests:()=>request<Requests>('GET','/api/v1/staff/treasury/requests'),
 detail:(id:string)=>request<Detail>('GET',`/api/v1/staff/treasury/requests/${id}`),
 withdrawals:(offset:number)=>request<Withdrawals>('GET',`/api/v1/staff/withdrawals?offset=${offset}`),
 propose:(body:Propose['requestBody']['content']['application/json'])=>request<Propose['responses'][201]['content']['application/json']>('POST','/api/v1/staff/treasury/requests',body),
 withdrawalDecision:(id:string,body:WithdrawDecision['requestBody']['content']['application/json'])=>request<WithdrawDecision['responses'][200]['content']['application/json']>('POST',`/api/v1/staff/withdrawals/${id}/decision`,body),
};
