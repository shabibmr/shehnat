import {createCipheriv,createDecipheriv,createHash,randomBytes} from 'node:crypto';
import {open,unlink,readFile} from 'node:fs/promises';
import {resolve} from 'node:path';
import {execFile} from 'node:child_process';
import {promisify} from 'node:util';
import {ApiError} from './auth.js';
const exec=promisify(execFile);
export const MAX_BYTES=5242880;
export function decodeEvidence(base64:string,mime:string):Buffer{
 if(base64.length>Math.ceil(MAX_BYTES/3)*4||! /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/.test(base64))throw new ApiError(400,'invalid_file_encoding');
 const data=Buffer.from(base64,'base64');
 if(!data.length||data.length>MAX_BYTES||data.toString('base64')!==base64)throw new ApiError(400,'invalid_file_size_or_encoding');
 const valid=mime==='application/pdf'?data.subarray(0,5).equals(Buffer.from('%PDF-')):mime==='image/jpeg'?data.subarray(0,3).equals(Buffer.from([255,216,255])):mime==='image/png'?data.subarray(0,8).equals(Buffer.from([137,80,78,71,13,10,26,10])):false;
 if(!valid)throw new ApiError(400,'file_signature_mismatch');return data;
}
export interface EvidenceStore {save(data:Buffer,mime:string):Promise<{storageKey:string;keyId:string;sha256:string}>;remove(key:string):Promise<void>;read?(key:string,keyId:string,sha256:string):Promise<Buffer>}
export function evidenceStore(env=process.env):EvidenceStore|undefined{
 const root=env.KYC_STORAGE_DIR, keyHex=env.KYC_ENCRYPTION_KEY_HEX,keyId=env.KYC_ENCRYPTION_KEY_ID,scanner=env.KYC_CLAMSCAN_PATH;
 if(!root||!keyHex||!keyId||!scanner)return undefined;
 if(!/^[0-9a-fA-F]{64}$/.test(keyHex)||!scanner.startsWith('/')||!root.startsWith('/'))throw Error('Invalid evidence configuration');
 const key=Buffer.from(keyHex,'hex');
 function path(name:string){if(!/^[a-f0-9]{64}$/.test(name))throw Error('invalid storage key');return resolve(root!,name)}
 return {
 async save(data){
 const id=randomBytes(32).toString('hex');const file=path(id);
 // Scan plaintext using stdin; no plaintext file on disk. No shell interpolation.
 // clamscan accepts "-" for standard input; spawn wrapper below supplies data.
 await scan(scanner!,data);
 const iv=randomBytes(12),cipher=createCipheriv('aes-256-gcm',key,iv);
 cipher.setAAD(Buffer.from(id));
 const encrypted=Buffer.concat([iv,cipher.update(data),cipher.final(),cipher.getAuthTag()]);
 const fd=await open(file,'wx',0o600);
 try{await fd.writeFile(encrypted);await fd.sync()}catch(e){await fd.close();await unlink(file).catch(()=>{});throw e}await fd.close();
 return {storageKey:id,keyId:keyId!,sha256:createHash('sha256').update(data).digest('hex')};
 },
 async remove(id){await unlink(path(id))},
 async read(id,expectedKey,hash){if(expectedKey!==keyId)throw new ApiError(503,'evidence_key_unavailable');const bytes=await readFile(path(id)).catch(e=>{if((e as {code?:string}).code==='ENOENT')throw new ApiError(503,'evidence_missing');throw e});if(bytes.length<28||bytes.length>MAX_BYTES+28)throw new ApiError(503,'evidence_corrupt');const c=createDecipheriv('aes-256-gcm',key,bytes.subarray(0,12));c.setAAD(Buffer.from(id));c.setAuthTag(bytes.subarray(-16));let data:Buffer;try{data=Buffer.concat([c.update(bytes.subarray(12,-16)),c.final()])}catch{throw new ApiError(503,'evidence_corrupt')}if(createHash('sha256').update(data).digest('hex')!==hash)throw new ApiError(503,'evidence_corrupt');return data;}
 };
}
async function scan(scanner:string,data:Buffer):Promise<void>{
 const {spawn}=await import('node:child_process');
 await new Promise<void>((ok,fail)=>{
 const child=spawn(scanner,['--no-summary','--stdout','-'],{stdio:['pipe','ignore','ignore'],shell:false});
 const timer=setTimeout(()=>{child.kill('SIGKILL');fail(new ApiError(503,'scanner_unavailable'))},30000);
 child.on('error',()=>{clearTimeout(timer);fail(new ApiError(503,'scanner_unavailable'))});
 child.on('close',code=>{clearTimeout(timer);if(code===0)ok();else fail(new ApiError(code===1?422:503,code===1?'unsafe_document':'scanner_unavailable'))});
 child.stdin.on('error',()=>{child.kill();fail(new ApiError(503,'scanner_unavailable'))});
 child.stdin.end(data);
 });
}
export function encryptSnapshot(value:unknown,env=process.env){
 const hex=env.KYC_ENCRYPTION_KEY_HEX,id=env.KYC_ENCRYPTION_KEY_ID;
 if(!hex||!id||!/^[a-fA-F0-9]{64}$/.test(hex))throw new ApiError(503,'kyc_encryption_unavailable');
 const iv=randomBytes(12),c=createCipheriv('aes-256-gcm',Buffer.from(hex,'hex'),iv);
 const bytes=Buffer.concat([iv,c.update(JSON.stringify(value),'utf8'),c.final(),c.getAuthTag()]);
 return {bytes,keyId:id,hash:createHash('sha256').update(bytes).digest('hex')};
}

export function decryptSnapshot(bytes:Buffer,keyId:string,hash:string,env=process.env):unknown{
 const hex=env.KYC_ENCRYPTION_KEY_HEX;
 if(!hex||keyId!==env.KYC_ENCRYPTION_KEY_ID||!/^[a-fA-F0-9]{64}$/.test(hex))throw new ApiError(503,'kyc_key_unavailable');
 if(bytes.length<28||createHash('sha256').update(bytes).digest('hex')!==hash)throw new ApiError(503,'kyc_snapshot_corrupt');
 const c=createDecipheriv('aes-256-gcm',Buffer.from(hex,'hex'),bytes.subarray(0,12));c.setAuthTag(bytes.subarray(-16));
 return JSON.parse(Buffer.concat([c.update(bytes.subarray(12,-16)),c.final()]).toString('utf8'));
}
