import test from 'node:test';
import assert from 'node:assert/strict';
import {Pool} from 'pg';
import {buildApp} from '../dist/app.js';

// Run only against the same disposable, migrated database as the existing
// integration suite. CI exercises the SQL with the restricted runtime login when configured.
test('investor read SQL runs against the migrated PostgreSQL schema',{skip:!process.env.DATABASE_URL},async()=>{
  const pool=new Pool({connectionString:process.env.RESTRICTED_ONBOARDING_DATABASE_URL ?? process.env.DATABASE_URL});
  const config={databaseUrl:process.env.DATABASE_URL,issuer:'https://investor-read-ci.invalid/',audience:'ci',jwksUrl:'https://investor-read-ci.invalid/jwks',port:8080,swagger:false};
  const app=await buildApp(config,pool,async token=>({issuer:config.issuer,subject:token,email:token+'@example.invalid',emailVerified:true}));
  const token=crypto.randomUUID(),headers={authorization:'Bearer '+token};
  try{
    const account=await app.inject({method:'POST',url:'/api/v1/auth/register',headers,payload:{firstName:'Synthetic',displayName:'Investor read smoke'}});
    assert.equal(account.statusCode,201,account.body);
    const list=await app.inject({url:'/api/v1/me/portfolio',headers});assert.equal(list.statusCode,200,list.body);assert.deepEqual(list.json().items,[]);assert.equal(list.json().hasMore,false);assert.deepEqual(list.json().summary,{contributedCents:'0',refundedCents:'0',holdingCount:'0',statusCounts:{live:'0',completed:'0',other:'0'}});assert.match(list.json().snapshot,/^[0-9a-f]{64}$/);
    const returns=await app.inject({url:'/api/v1/me/returns?limit=5&offset=0',headers});assert.equal(returns.statusCode,200,returns.body);assert.deepEqual(returns.json().items,[]);assert.equal(returns.json().hasMore,false);assert.match(returns.json().snapshot,/^[0-9a-f]{64}$/);
    const unavailable=crypto.randomUUID();
    assert.equal((await app.inject({url:'/api/v1/listings/'+unavailable+'/progress',headers})).statusCode,404);
    assert.equal((await app.inject({url:'/api/v1/me/portfolio/'+unavailable,headers})).statusCode,404);
    assert.equal((await app.inject({url:'/api/v1/listings/'+unavailable,headers})).statusCode,404);
  }finally{await app.close();await pool.end();}
});
