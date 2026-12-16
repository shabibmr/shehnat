import {serializeWalletStatement} from './a07-wallet-statement.js';
// Internal-only renderer. Caller supplies trusted actor-bound server records.
type Pages=Parameters<typeof serializeWalletStatement>[0];
// ASCII representation is lossless for arbitrary journal kinds, including controls.
function visible(s:string){return Array.from(s,c=>{const n=c.codePointAt(0)!;return n>=32&&n<=126&&c!=='\\'?c:'\\u{'+n.toString(16)+'}'}).join('')}
function literal(s:string){return '('+s.replace(/[\\()]/g,'\\$&')+')'}
export function renderWalletStatementPdf(pages:Pages){
 const {statement:s,sha256}=serializeWalletStatement(pages);
 const lines=['Wallet statement | USD | amounts in cents','Period: '+s.from+' through '+s.through+' (UTC)','Statement SHA-256: '+sha256,'Snapshot: '+s.snapshot,'Opening: '+s.openingCents,'Credits: '+s.creditsCents,'Debits: '+s.debitsCents,'Closing: '+s.closingCents,'Withdrawal hold: '+s.withdrawalHoldCents,'Compliance hold: '+s.complianceHoldCents,'Journal count: '+s.journalCount,''];
 for(const row of s.items)lines.push('Journal: '+row.id,'Posted: '+row.posted_at,'Kind: '+visible(row.kind),'Amount cents: '+row.amount_cents,'Account: wallet','');
 const wrapped=lines.flatMap(line=>line.match(/.{1,86}/g)??['']);
 const sheets:string[][]=[];for(let i=0;i<wrapped.length;i+=48)sheets.push(wrapped.slice(i,i+48));
 const objects:string[]=['<< /Type /Catalog /Pages 2 0 R >>','<< /Type /Pages /Count '+sheets.length+' /Kids ['+sheets.map((_,i)=>(4+i*2)+' 0 R').join(' ')+'] >>','<< /Type /Font /Subtype /Type1 /BaseFont /Courier >>'];
 for(let i=0;i<sheets.length;i++){
  const page=4+i*2;
  const stream='BT /F1 9 Tf 36 800 Td 15 TL\n'+sheets[i].map(line=>literal(line)+' Tj T*').join('\n')+'\n'+literal('Page '+(i+1)+' / '+sheets.length)+' Tj ET\n';
  objects.push('<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Resources << /Font << /F1 3 0 R >> >> /Contents '+(page+1)+' 0 R >>','<< /Length '+Buffer.byteLength(stream,'ascii')+' >>\nstream\n'+stream+'endstream');
 }
 let pdf='%PDF-1.4\n';const offsets=[0];
 for(let i=0;i<objects.length;i++){offsets.push(Buffer.byteLength(pdf,'ascii'));pdf+=(i+1)+' 0 obj\n'+objects[i]+'\nendobj\n'}
 const xref=Buffer.byteLength(pdf,'ascii');
 pdf+='xref\n0 '+offsets.length+'\n0000000000 65535 f \n'+offsets.slice(1).map(x=>String(x).padStart(10,'0')+' 00000 n \n').join('')+'trailer\n<< /Size '+offsets.length+' /Root 1 0 R >>\nstartxref\n'+xref+'\n%%EOF\n';
 return {sha256,bytes:Buffer.from(pdf,'ascii')};
}
