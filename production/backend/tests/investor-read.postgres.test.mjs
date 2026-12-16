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
    // DEF-09 records this empty-account read. No latency target is approved.
    const portfolioStarted=performance.now();
    const list=await app.inject({url:'/api/v1/me/portfolio',headers});
    const portfolioElapsedMs=Math.round((performance.now()-portfolioStarted)*1000)/1000;
    assert.equal(list.statusCode,200,list.body);
    console.log(JSON.stringify({event:'investor_empty_account_portfolio_read',holdingCount:list.json().summary.holdingCount,elapsed_ms:portfolioElapsedMs}));
    assert.deepEqual(list.json().items,[]);assert.equal(list.json().hasMore,false);assert.deepEqual(list.json().summary,{contributedCents:'0',refundedCents:'0',holdingCount:'0',statusCounts:{live:'0',completed:'0',other:'0'}});assert.match(list.json().snapshot,/^[0-9a-f]{64}$/);
    const returns=await app.inject({url:'/api/v1/me/returns?limit=5&offset=0',headers});assert.equal(returns.statusCode,200,returns.body);assert.deepEqual(returns.json().items,[]);assert.equal(returns.json().hasMore,false);assert.match(returns.json().snapshot,/^[0-9a-f]{64}$/);
    assert.equal(returns.headers['cache-control'],'no-store');
    const repeat=await app.inject({url:'/api/v1/me/returns?limit=1&offset=100000&snapshot='+returns.json().snapshot,headers});
    assert.equal(repeat.statusCode,200,repeat.body);assert.deepEqual(repeat.json(),returns.json());
    const stale=await app.inject({url:'/api/v1/me/returns?snapshot='+('0'.repeat(64)),headers});
    assert.equal(stale.statusCode,409,stale.body);assert.equal(stale.json().code,'financial_snapshot_changed');
    assert.equal(stale.headers['cache-control'],'no-store');
    for(const query of ['limit=0','limit=101','offset=-1','offset=100001','snapshot=bad','partyId='+crypto.randomUUID(),'limit=1&limit=2']){
      const invalid=await app.inject({url:'/api/v1/me/returns?'+query,headers});
      assert.equal(invalid.statusCode,400,invalid.body);assert.equal(invalid.json().code,'invalid_request');
    }
    const denied=await app.inject({url:'/api/v1/me/returns'});
    assert.equal(denied.statusCode,401,denied.body);
    const summary=await app.inject({url:'/api/v1/me/returns/summary',headers});
    assert.equal(summary.statusCode,200,summary.body);assert.equal(summary.headers['cache-control'],'no-store');
    assert.deepEqual(summary.json(),{allocationCount:'0',capitalCents:'0',profitLossCents:'0',payoutCents:'0',snapshot:returns.json().snapshot});
    const bound=await app.inject({url:'/api/v1/me/returns/summary?snapshot='+returns.json().snapshot,headers});
    assert.equal(bound.statusCode,200,bound.body);assert.deepEqual(bound.json(),summary.json());
    const staleSummary=await app.inject({url:'/api/v1/me/returns/summary?snapshot='+('0'.repeat(64)),headers});
    assert.equal(staleSummary.statusCode,409,staleSummary.body);assert.equal(staleSummary.json().code,'financial_snapshot_changed');
    for(const query of ['snapshot=bad','limit=1','partyId='+crypto.randomUUID()]){
      const invalid=await app.inject({url:'/api/v1/me/returns/summary?'+query,headers});
      assert.equal(invalid.statusCode,400,invalid.body);assert.equal(invalid.json().code,'invalid_request');
    }
    assert.equal((await app.inject({url:'/api/v1/me/returns/summary'})).statusCode,401);
    const unavailable=crypto.randomUUID();
    assert.equal((await app.inject({url:'/api/v1/listings/'+unavailable+'/progress',headers})).statusCode,404);
    assert.equal((await app.inject({url:'/api/v1/me/portfolio/'+unavailable,headers})).statusCode,404);
    assert.equal((await app.inject({url:'/api/v1/listings/'+unavailable,headers})).statusCode,404);
  }finally{await app.close();await pool.end();}
});
