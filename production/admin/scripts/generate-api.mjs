// Generate from the actual Fastify route registration, not a live server.
// No DB connection, Firebase configuration, network listener or live secrets.
import {readFile,writeFile} from 'node:fs/promises';
import openapiTS,{astToString} from 'openapi-typescript';
import {buildApp} from '../../backend/dist/app.js';

const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'offline',
  jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const fail=async()=>{throw new Error('Offline contract generation attempted runtime access')};
const app=await buildApp(config,{query:fail,connect:fail},fail);
let generated;
try{
  await app.ready();
  const document=app.swagger();
  generated='// Generated from the backend OpenAPI contract. Do not edit.\n'+
    astToString(await openapiTS(document,{alphabetize:true}));
}finally{await app.close()}
const output=new URL('../src/api/schema.d.ts',import.meta.url);
if(process.argv.includes('--check')){
  if(await readFile(output,'utf8')!==generated)throw new Error('Generated API schema is stale. Run npm run gen:api.');
}else{
  await writeFile(output,generated,'utf8');
}
