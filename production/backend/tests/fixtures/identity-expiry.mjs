import {randomUUID} from 'node:crypto';

// An already approved identity check with a chosen ID expiry date, without
// driving the whole first-time KYC flow. Workflow and FK triggers are skipped.
export async function approvedIdentity(pool,partyId,userId,daysFromToday){
 const c=await pool.connect(),application=randomUUID(),version=randomUUID();
 try{
  await c.query('BEGIN');await c.query('SET LOCAL session_replication_role=replica');
  await c.query("INSERT INTO applications(id,application_number,party_id,application_type,status,current_revision,submitted_at,approved_at) VALUES($1,$3,$2,'identity_kyc','approved',1,now(),now())",[application,partyId,'CI-'+application.slice(-27)]);
  await c.query("INSERT INTO application_versions(id,application_id,revision,submitted_data_encrypted,encryption_key_id,submitted_by,content_hash) VALUES($1,$2,1,'\\x00','ci',$3,repeat('0',64))",[version,application,userId]);
  await c.query('INSERT INTO identity_document_expiries(application_version_id,expiry_date) VALUES($1,current_date+$2::integer)',[version,daysFromToday]);
  await c.query('COMMIT');
 }catch(e){await c.query('ROLLBACK');throw e}finally{c.release()}
 // The record is immutable to the application; only this fixture rewrites it.
 const set=async days=>{
  const x=await pool.connect();
  try{
   await x.query('BEGIN');await x.query('SET LOCAL session_replication_role=replica');
   await x.query('UPDATE identity_document_expiries SET expiry_date=current_date+$2::integer WHERE application_version_id=$1',[version,days]);
   await x.query('COMMIT');
  }catch(e){await x.query('ROLLBACK');throw e}finally{x.release()}
 };
 return {version,set};
}

// Expiry blocks nothing until renewals can be approved (237, 246).
export const publishRenewal=pool=>pool.query("UPDATE approval_workflows SET status='published',published_at=now() WHERE code='kyc_renewal' AND status='draft'");
