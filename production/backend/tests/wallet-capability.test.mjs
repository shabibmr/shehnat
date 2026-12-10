import test from 'node:test';
import assert from 'node:assert/strict';
import {buildApp} from '../dist/app.js';
const config={databaseUrl:'',issuer:'https://test.invalid/',audience:'test',jwksUrl:'https://test.invalid/jwks',port:8080,swagger:false};
for(const enabled of [false,true])test('wallet reports the existing internal-funding gate: '+enabled,async()=>{
  const query=async(sql,args)=>{
    if(sql.includes('FROM users u LEFT JOIN parties'))return {rows:[{id:'user-1',account_type:'customer',party_id:'party-1',permissions:[]}],rowCount:1};
    if(sql.startsWith('BEGIN')||sql==='COMMIT'||sql==='ROLLBACK')return {rows:[],rowCount:0};
    if(sql.includes('SELECT la.kind'))return {rows:[{kind:'wallet',balance_cents:'5000'}],rowCount:1};
    if(sql.includes('AS blocked'))return {rows:[{blocked:false}],rowCount:1};
    if(sql==='SELECT internal_funding_enabled() enabled')return {rows:[{enabled}],rowCount:1};
    throw Error('Unexpected wallet query');
  };
  const pool={query,connect:async()=>({query,release(){}})};
  const app=await buildApp(config,pool,async()=>({issuer:config.issuer,subject:'user-1',emailVerified:true}));
  try{const response=await app.inject({url:'/api/v1/me/wallet',headers:{authorization:'Bearer t'}});assert.equal(response.statusCode,200,response.body);assert.equal(response.json().financialExecutionEnabled,enabled);assert.equal(response.json().walletBalanceCents,'5000');}finally{await app.close();}
});
