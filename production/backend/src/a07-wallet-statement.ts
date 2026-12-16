import {createHash} from 'node:crypto';
// Internal renderer only: caller must supply pages from the same authorized
// actor-scoped, unfiltered wallet read. A snapshot is not an access token.
type Summary={from:string;through:string;currency:string;asOf:string;openingCents:string;creditsCents:string;debitsCents:string;closingCents:string;withdrawalHoldCents:string;complianceHoldCents:string;journalCount:string;snapshot:string};
type Row={id:string;kind:string;posted_at:string;amount_cents:string;account_kind:string};
type Page={items:readonly Row[];nextCursor:string|null;summary:Summary};
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
const fail=():never=>{throw Error('invalid or incomplete wallet statement')};
function cents(x:string){if(typeof x!=='string'||!/^(0|-?[1-9][0-9]*)$/.test(x))return fail();return BigInt(x)}
function day(x:string){if(typeof x!=='string'||!/^\d{4}-\d{2}-\d{2}$/.test(x)||x.startsWith('0000'))return fail();const t=Date.parse(x+'T00:00:00Z');if(!Number.isFinite(t)||new Date(t).toISOString().slice(0,10)!==x)return fail();return t}
function stamp(x:string){if(typeof x!=='string'||!/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(?:\.\d+)?(?:Z|[+-]\d{2}:\d{2})$/.test(x))return fail();day(x.slice(0,10));const t=Date.parse(x);if(!Number.isFinite(t))return fail();return t}
const fields=['openingCents','creditsCents','debitsCents','closingCents','withdrawalHoldCents','complianceHoldCents','journalCount'] as const;
function identity(s:Summary){return JSON.stringify([s.from,s.through,s.currency,s.snapshot,...fields.map(k=>s[k])])}
export function serializeWalletStatement(pages:readonly Page[]){
 if(!Array.isArray(pages)||!pages.length)return fail();
 const first=pages[0].summary;const start=day(first.from),end=day(first.through)+86400000;
 if(end<=start||first.currency!=='USD'||!/^[0-9a-f]{64}$/.test(first.snapshot))return fail();
 stamp(first.asOf);for(const k of fields)cents(first[k]);
 const rows:Row[]=[];let previous:string|null=null,credit=0n,debit=0n;
 for(let i=0;i<pages.length;i++){
  const page=pages[i];if(identity(page.summary)!==identity(first)||!Array.isArray(page.items)||page.items.length>100)return fail();
  stamp(page.summary.asOf);
  for(const row of page.items){
   if(!row||typeof row.id!=='string'||!uuid.test(row.id)||(previous!==null&&row.id>=previous)||row.account_kind!=='wallet'||typeof row.kind!=='string'||!row.kind.length)return fail();
   const time=stamp(row.posted_at);if(time<start||time>=end)return fail();
   const amount=cents(row.amount_cents);if(amount>0n)credit+=amount;else debit-=amount;
   rows.push({id:row.id,kind:row.kind,posted_at:row.posted_at,amount_cents:row.amount_cents,account_kind:'wallet'});previous=row.id;
  }
  if(i===pages.length-1){if(page.nextCursor!==null)return fail();}
  else if(!page.items.length||page.nextCursor!==previous)return fail();
 }
 if(credit!==cents(first.creditsCents)||debit!==cents(first.debitsCents)||BigInt(rows.length)!==cents(first.journalCount)||cents(first.openingCents)+credit-debit!==cents(first.closingCents))return fail();
 const statement={currency:'USD',from:first.from,through:first.through,snapshot:first.snapshot,openingCents:first.openingCents,creditsCents:first.creditsCents,debitsCents:first.debitsCents,closingCents:first.closingCents,withdrawalHoldCents:first.withdrawalHoldCents,complianceHoldCents:first.complianceHoldCents,journalCount:first.journalCount,items:rows};
 const json=JSON.stringify(statement);
 return {statement,sha256:createHash('sha256').update(json).digest('hex'),json};
}
