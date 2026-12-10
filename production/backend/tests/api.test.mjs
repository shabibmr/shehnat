import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
import {ApiError} from '../dist/auth.js';
const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
test('health, public metadata and authentication',async()=>{const pool={query:async()=>({rows:[],rowCount:0})};const app=await buildApp(config,pool,async()=>{throw new ApiError(401,'invalid_token')});try{assert.equal((await app.inject('/health/live')).statusCode,200);assert.equal((await app.inject('/api/v1/meta/countries')).statusCode,200);assert.equal((await app.inject('/api/v1/me')).statusCode,401);assert.equal((await app.inject({url:'/api/v1/me',headers:{authorization:'Bearer invalid'}})).statusCode,401);assert.equal((await app.inject('/api/v1/staff/settings')).statusCode,401)}finally{await app.close()}});
test('OpenAPI includes routes and no monetary execution',async()=>{const app=await buildApp(config,{query:async()=>({rows:[]})},async()=>{throw new ApiError(401,'invalid_token')});try{await app.ready();const spec=app.swagger();assert.ok(spec.paths['/api/v1/me']);assert.ok(spec.paths['/api/v1/staff/approvals/{id}/actions']);assert.equal(spec.paths['/api/v1/withdrawals'],undefined)}finally{await app.close()}});
