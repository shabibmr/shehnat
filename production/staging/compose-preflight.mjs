import {readFileSync} from 'node:fs';
import {pathToFileURL} from 'node:url';
import {validateStaging} from './staging-preflight.mjs';
// Validate the effective model, not just the input dotenv. Never log the rendered model.
export function validateCompose(model,validateEnvironment=validateStaging){
 const reject=(label)=>{throw Error('Unsafe effective staging Compose configuration: '+label)};
 const services=model?.services;
 if(!services||Object.keys(services).sort().join(',')!=='backend,scanner-update,web')reject('service inventory');
 const {backend,web}=services, scanner=services['scanner-update'];
 for(const [name,service] of Object.entries(services)){
  if(service.privileged||service.network_mode||service.pid||service.ipc||service.cap_add?.length||service.devices?.length||!service.security_opt?.includes('no-new-privileges:true'))reject(name+' isolation');
  if(name!=='web'&&service.ports?.length)reject(name+' published ports');
 }
 const ports=web.ports;
 if(ports?.length!==1||ports[0].host_ip!=='127.0.0.1'||String(ports[0].published)!=='18080'||Number(ports[0].target)!==8080||(ports[0].protocol??'tcp')!=='tcp')reject('loopback-only web port');
 const env=backend.environment??{};
 validateEnvironment(env);
 for(const [key,value] of Object.entries({PORT:'8080',ENABLE_SWAGGER:'false',SHEHNAT_RUNTIME_ENV:'staging',REQUIRE_VERIFIED_DB_TLS:'true',KYC_STORAGE_DIR:'/var/lib/shehnat/evidence',KYC_CLAMSCAN_PATH:'/usr/bin/clamscan',KYC_ENCRYPTION_KEY_ID:'staging-v1',TRUST_PROXY_HOPS:'2'})){
  if(env[key]!==value)reject('backend '+key);
 }
 if(!backend.cap_drop?.includes('ALL')||!backend.healthcheck?.test||backend.healthcheck.disable||web.depends_on?.backend?.condition!=='service_healthy')reject('backend isolation and readiness');
 const mounts=(service,expected)=>{
  const actual=service.volumes??[];
  if(actual.length!==expected.length)reject('persistent mount count');
  for(const [source,target,readOnly] of expected){
   if(!actual.some(v=>v.type==='volume'&&v.source===source&&v.target===target&&Boolean(v.read_only)===readOnly))reject('persistent mount '+source);
  }
 };
 mounts(backend,[['evidence','/var/lib/shehnat/evidence',false],['signatures','/var/lib/clamav',true]]);
 mounts(scanner,[['signatures','/var/lib/clamav',false]]);
 mounts(web,[]);
 for(const name of ['evidence','signatures']){
  const volume=model.volumes?.[name];
  if(!volume||volume.external||volume.name!=='shehnat-staging_'+name||volume.driver_opts|| (volume.driver&&volume.driver!=='local'))reject('named volume '+name);
 }
 if(!env.FIREBASE_API_KEY||web.build?.args?.VITE_FIREBASE_API_KEY!==env.FIREBASE_API_KEY||web.build?.args?.VITE_FIREBASE_PROJECT_ID!==env.FIREBASE_PROJECT_ID)reject('frontend/backend Firebase identity');
 return {mfaEnforced:env.REQUIRE_STAFF_MFA==='true'};
}
if(process.argv[1]&&import.meta.url===pathToFileURL(process.argv[1]).href){
 try{validateCompose(JSON.parse(readFileSync(0,'utf8')));console.log('Effective staging Compose configuration passed')}
 catch{console.error('Effective staging Compose configuration refused; inspect privately without printing secrets');process.exitCode=1}
}
