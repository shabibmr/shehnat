import {createServer} from 'node:https';
import {generateKeyPairSync,createPrivateKey,createPublicKey,sign} from 'node:crypto';
import {readFileSync,writeFileSync} from 'node:fs';
import {join,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
const state=join(dirname(fileURLToPath(import.meta.url)),'.state');
export const issuer='https://securetoken.google.com/adm-006-local';
export const audience='adm-006-local';
const keyFile=join(state,'signing.pem');
const b64=x=>Buffer.from(JSON.stringify(x)).toString('base64url');
export function token(subject,overrides={}){
 if(!/^[a-z][a-z0-9-]{0,63}$/.test(subject))throw Error('Invalid synthetic subject');
 const now=Math.floor(Date.now()/1000);
 const data=b64({alg:'RS256',kid:'adm006-local'})+'.'+b64({sub:subject,iss:issuer,aud:audience,iat:now,exp:now+600,email:subject+'@adm006.example.invalid',email_verified:true,firebase:{sign_in_second_factor:'totp'},...overrides});
 return data+'.'+sign('RSA-SHA256',Buffer.from(data),createPrivateKey(readFileSync(keyFile))).toString('base64url');
}
if(process.argv[1]===fileURLToPath(import.meta.url)){
 if(process.argv[2]==='init'){
  const {privateKey}=generateKeyPairSync('rsa',{modulusLength:2048});
  writeFileSync(keyFile,privateKey.export({type:'pkcs8',format:'pem'}),{mode:0o600,flag:'wx'});
 }else if(process.argv[2]==='serve'){
  const key=createPublicKey(readFileSync(keyFile)).export({format:'jwk'});
  const server=createServer({key:readFileSync(join(state,'tls.key')),cert:readFileSync(join(state,'tls.crt'))},(req,res)=>{
   if(req.method!=='GET'||req.url!=='/jwks'){res.writeHead(404).end();return}
   res.writeHead(200,{'Content-Type':'application/json','Cache-Control':'no-store'}).end(JSON.stringify({keys:[{...key,kid:'adm006-local',alg:'RS256',use:'sig'}]}));
  });server.listen(54443,'127.0.0.1');
 }else if(process.argv[2]==='token'){
  console.log(token(process.argv[3]??'',{exp:Math.floor(Date.now()/1000)+900}));
 }else throw Error('Expected init, serve or token');
}
