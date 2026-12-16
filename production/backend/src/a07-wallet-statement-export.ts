import {serializeWalletStatement} from './a07-wallet-statement.js';
// Internal-only: input must originate from the trusted authorized server read.
type Pages=Parameters<typeof serializeWalletStatement>[0];
function cell(value:string, numeric=false){
 // Exact signed integer fields are emitted as numeric text; never coerce to Number.
 if(numeric){if(!/^(0|-?[1-9][0-9]*)$/.test(value))throw Error('invalid amount');return value;}
 // Prevent spreadsheet formula evaluation even after leading whitespace.
 const safe=/^[\s\uFEFF]*[=+\-@]|^[\t\r\n]/u.test(value)?"'"+value:value;
 return '"'+safe.replace(/"/g,'""')+'"';
}
export function renderWalletStatementCsv(pages:Pages){
 const {statement:s,sha256}=serializeWalletStatement(pages);
 const rows=[
 ['statement_sha256',sha256],['snapshot',s.snapshot],['currency',s.currency],['from',s.from],['through',s.through],
 ['opening_cents',s.openingCents],['credits_cents',s.creditsCents],['debits_cents',s.debitsCents],['closing_cents',s.closingCents],
 ['withdrawal_hold_cents',s.withdrawalHoldCents],['compliance_hold_cents',s.complianceHoldCents],['journal_count',s.journalCount]
 ];
 const lines=rows.map(([key,value],i)=>cell(key)+','+cell(value,i>=5));
 lines.push(['journal_id','kind','posted_at','amount_cents','account_kind'].map(x=>cell(x)).join(','));
 for(const row of s.items)lines.push([cell(row.id),cell(row.kind),cell(row.posted_at),cell(row.amount_cents,true),cell(row.account_kind)].join(','));
 return {sha256,bytes:lines.join('\r\n')+'\r\n'};
}
