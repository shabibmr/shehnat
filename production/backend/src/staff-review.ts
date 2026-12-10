import type {PoolClient} from 'pg';
import {ApiError} from './auth.js';
export async function staffApplicationReview(c:PoolClient,actor:string,id:string,subject:'identity_kyc'|'manager_registration',mode:'detail'|'download'|'decision',document?:string,trace?:string){
 try{
 const x=(await c.query('SELECT public.staff_application_review($1,$2,$3,$4,$5,$6) result',[actor,id,subject,mode,document??null,trace??null])).rows[0].result;
 if(mode!=='download')x.submitted_data_encrypted=Buffer.from(x.submitted_data_encrypted,'hex');
 return x;
 }catch(e){const code=(e as {code?:string}).code;if(code==='42501')throw new ApiError(403,'assigned_reviewer_required');if(code==='P0002')throw new ApiError(404,'not_found');if(code==='40001')throw new ApiError(409,'stale_revision');if(code==='22023')throw new ApiError(400,'invalid_review');throw e}
}
