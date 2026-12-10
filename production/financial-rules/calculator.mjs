// Pure reference implementation. No DB access, no authorization or live posting.
const integer=(x,name)=>{if(typeof x!=='string'||!/^\d+$/.test(x))throw new Error('invalid '+name);return BigInt(x)};
const sum=xs=>xs.reduce((a,b)=>a+b,0n);
const cmp=(a,b)=>a<b?-1:a>b?1:0;
export function allocate(pool, rows){
 const total=sum(rows.map(r=>r.capital)); if(total<=0n)throw new Error('no capital');
 const abs=pool<0n?-pool:pool, sign=pool<0n?-1n:1n;
 const a=rows.map(r=>({...r,result:abs*r.capital/total,remainder:abs*r.capital%total}));
 let left=abs-sum(a.map(r=>r.result));
 a.sort((x,y)=>cmp(y.remainder,x.remainder)||cmp(x.id,y.id));
 for(let i=0;left>0n;i++,left--)a[i].result++;
 return a.sort((x,y)=>cmp(x.id,y.id)).map(r=>({...r,result:r.result*sign}));
}
export function calculate(input){
 const receipts=integer(input.receiptsCents,'receipts'),cost=integer(input.paidCostCents,'cost'),pct=integer(input.poolPctMillionths,'percentage');
 if(pct<400000n||pct>950000n)throw new Error('pool percentage outside range');
 if(!Array.isArray(input.contributions)||!input.contributions.length)throw new Error('no contributions');
 const seen=new Set();
 const rows=input.contributions.map(r=>{if(typeof r.id!=='string'||!r.id||seen.has(r.id)||!['manager','investor','treasury'].includes(r.source))throw new Error('invalid contribution');seen.add(r.id);const capital=integer(r.capitalCents,'capital');if(capital<=0n)throw new Error('zero capital');return {id:r.id,source:r.source,capital}});
 const capital=sum(rows.map(r=>r.capital)),gross=receipts-cost;
 if(capital+gross<0n)throw new Error('loss exceeds capital');
 const fee=gross>0n?(receipts/100n<gross?receipts/100n:gross):0n,net=gross-fee,manager=net>0n?net*(1000000n-pct)/1000000n:0n,pool=net-manager;
 const allocations=allocate(pool,rows).map(r=>({id:r.id,source:r.source,capital:r.capital,result:r.result,payout:r.capital+r.result}));
 if(allocations.some(r=>r.payout<0n))throw new Error('negative payout');
 if(input.shareholderListing)throw new Error('shareholder distribution requires approved policy');
 const escrow=capital+gross;
 if(sum(allocations.map(r=>r.payout))+manager+fee!==escrow)throw new Error('conservation failure');
 const output={capital,gross,fee,net,manager,pool,escrow,allocations};
 return JSON.parse(JSON.stringify(output,(_,v)=>typeof v==='bigint'?v.toString():v));
}
