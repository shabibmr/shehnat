import {test} from 'node:test';import assert from 'node:assert/strict';import {renderWalletStatementCsv} from '../dist/a07-wallet-statement-export.js';import {serializeWalletStatement} from '../dist/a07-wallet-statement.js';
const id='00000000-0000-7000-8000-000000000001';
const summary={from:'2026-12-01',through:'2026-12-01',currency:'USD',asOf:'2026-12-02T00:00:00Z',openingCents:'9007199254740994',creditsCents:'0',debitsCents:'9007199254740993',closingCents:'1',withdrawalHoldCents:'0',complianceHoldCents:'0',journalCount:'1',snapshot:'a'.repeat(64)};
const row={id,kind:'  =SUM("x",1)',posted_at:'2026-12-01T00:00:00Z',amount_cents:'-9007199254740993',account_kind:'wallet'};
const pages=[{summary,items:[row],nextCursor:null}];
test('A07 CSV exact signed cents, statement identity, formula neutralization and deterministic bytes',()=>{const r=renderWalletStatementCsv(pages);assert.equal(r.sha256,serializeWalletStatement(pages).sha256);assert.ok(r.bytes.includes('"statement_sha256","'+r.sha256+'"'));assert.ok(r.bytes.includes('"opening_cents",9007199254740994'));assert.ok(r.bytes.includes('"'+id+'","\'  =SUM(""x"",1)","2026-12-01T00:00:00Z",-9007199254740993,"wallet"'));assert.deepEqual(r,renderWalletStatementCsv(pages));});
test('A07 CSV refuses incomplete statements',()=>assert.throws(()=>renderWalletStatementCsv([{...pages[0],items:[]}]),/invalid or incomplete/));
