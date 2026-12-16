import {test} from 'node:test';import assert from 'node:assert/strict';import {listingActivityCsv} from '../dist/listing-activity-report.js';
const id='00000000-0000-7000-8000-000000000001';
const row={id,status:'live',createdAt:'2024-02-29T00:00:00Z',approvedVersionId:null};
test('A07 listing CSV preserves valid leap date and exact output',()=>{assert.equal(listingActivityCsv([row]),'id,status,created_at,approved_version_id\r\n'+id+',live,2024-02-29T00:00:00Z,\r\n');});
test('A07 listing CSV rejects malformed rows and calendar rollover',()=>{for(const createdAt of ['2023-02-29T00:00:00Z','2024-02-30T00:00:00Z','0000-01-01T00:00:00Z'])assert.throws(()=>listingActivityCsv([{...row,createdAt}]),/invalid export row/);for(const x of [null,undefined,{},'bad'])assert.throws(()=>listingActivityCsv([x]),/invalid export row/);assert.throws(()=>listingActivityCsv(Array(101).fill(row)),/invalid export size/);});
