import {test} from 'node:test';
import assert from 'node:assert/strict';
import {treasuryExportCsv} from '../dist/operational-activity-reports.js';
const id='00000000-0000-7000-8000-000000000001';
const row={id,listingId:id,requestType:'overdue_fill',status:'approved',amountCents:'9007199254740993',createdAt:'2024-02-29T00:00:00Z'};
test('A07 treasury export preserves exact cents and valid leap day',()=>{
 const expected='id,listing_id,request_type,status,amount_cents,created_at\r\n'+[id,id,row.requestType,row.status,row.amountCents,row.createdAt].join(',')+'\r\n';
 assert.equal(treasuryExportCsv([row]),expected);
 assert.equal(treasuryExportCsv([row]),treasuryExportCsv([row]));
});
test('A07 treasury export rejects normalized invalid dates and malformed rows',()=>{
 for(const createdAt of ['2023-02-29T00:00:00Z','2024-02-30T00:00:00Z','2024-04-31T00:00:00+00:00','0000-01-01T00:00:00Z']) assert.throws(()=>treasuryExportCsv([{...row,createdAt}]),/invalid export row/);
 for(const invalid of [null,undefined,{},'untrusted']) assert.throws(()=>treasuryExportCsv([invalid]),/invalid export row/);
});
