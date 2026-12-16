import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';

const config={databaseUrl:'',issuer:'https://id.example.invalid/',audience:'test',jwksUrl:'https://id.example.invalid/jwks',port:8080,swagger:false};
const limited=async(cfg)=>{
 const app=await buildApp(cfg,{query:async()=>({rows:[]})},async()=>{throw Error('unused')});
 const get=(client,url='/api/v1/meta/categories')=>app.inject({url,remoteAddress:'10.0.0.2',headers:{'x-forwarded-for':client+', 172.18.0.1'}});
 return {app,get};
};

test('behind trusted proxies each client has its own limit and health checks are free',async()=>{
 const {app,get}=await limited({...config,trustProxyHops:2});
 try{
  for(let i=0;i<100;i++)await get('203.0.113.1');
  assert.equal((await get('203.0.113.1')).statusCode,429);
  assert.notEqual((await get('203.0.113.2')).statusCode,429);
  assert.equal((await get('203.0.113.1','/health/live')).statusCode,200);
 }finally{await app.close()}
});

test('forwarded addresses are ignored unless proxies are configured',async()=>{
 const {app,get}=await limited(config);
 try{
  for(let i=0;i<100;i++)await get('203.0.113.1');
  assert.equal((await get('203.0.113.2')).statusCode,429);
 }finally{await app.close()}
});
