import {request,requestBlob} from './client';
import type {paths} from './schema';
type Queue=paths['/api/v1/staff/bank-accounts']['get']['responses'][200]['content']['application/json'];
type Detail=paths['/api/v1/staff/bank-accounts/{id}']['get']['responses'][200]['content']['application/json'];
type Decision=paths['/api/v1/staff/bank-accounts/{id}/decision']['post'];
export type BankStatus=Queue['items'][number]['status']|'returned';
export type BankDetail=Omit<Detail,'status'> & {status:BankStatus};
const base='/api/v1/staff/bank-accounts';
const path=(id:string)=>base+'/'+encodeURIComponent(id);
export const bankQueue=(status:BankStatus,after:string|null)=>request<Queue>('GET',base+'?'+new URLSearchParams(after?{status,after}:{status}));
export const bankDetail=(id:string)=>request<Detail>('GET',path(id));
export const bankProof=(id:string)=>requestBlob(path(id)+'/proof');
export const decideBankAccount=(id:string,body:Omit<Decision['requestBody']['content']['application/json'],'action'> & {action:'verify'|'reject'|'return'})=>
 request<Decision['responses'][200]['content']['application/json']>('POST',path(id)+'/decision',body);
