import {test} from 'node:test';import assert from 'node:assert/strict';import {buildApp} from '../dist/app.js';
const config={databaseUrl:'postgresql://unused.invalid/unused',issuer:'https://swagger-ci.invalid/',audience:'ci',jwksUrl:'https://swagger-ci.invalid/jwks',port:8080};
const pool={async query(){assert.fail('documentation must not query database')},async connect(){assert.fail('documentation must not acquire connection')}};
const verify=async()=>{assert.fail('documentation must not authenticate')};
test('upgraded Swagger UI serves its enabled OpenAPI endpoint and leaves disabled documentation unregistered',async()=>{
 const enabled=await buildApp({...config,swagger:true},pool,verify);
 try{await enabled.ready();const r=await enabled.inject('/documentation/json');assert.equal(r.statusCode,200,r.body);const spec=r.json();assert.equal(spec.info.title,'SHEHNAT API');assert.equal(spec.components.securitySchemes.bearerAuth.scheme,'bearer');assert.ok(spec.paths['/api/v1/me']);}finally{await enabled.close()}
 const disabled=await buildApp({...config,swagger:false},pool,verify);
 try{await disabled.ready();assert.equal(disabled.hasRoute({method:'GET',url:'/documentation/json'}),false)}finally{await disabled.close()}
});
