import test from 'node:test';
import assert from 'node:assert/strict';
import {decodeEvidence,encryptSnapshot,evidenceStore} from '../dist/kyc-evidence.js';
test('signature and base64 validation',()=>{const pdf=Buffer.from('%PDF-1.7');assert.deepEqual(decodeEvidence(pdf.toString('base64'),'application/pdf'),pdf);assert.throws(()=>decodeEvidence(pdf.toString('base64'),'image/png'));assert.throws(()=>decodeEvidence('abcd!','application/pdf'));});
test('snapshot encrypted with random nonce',()=>{const env={KYC_ENCRYPTION_KEY_HEX:'ab'.repeat(32),KYC_ENCRYPTION_KEY_ID:'test'};const a=encryptSnapshot({idNumber:'private'},env),b=encryptSnapshot({idNumber:'private'},env);assert.notEqual(a.hash,b.hash);assert.equal(a.bytes.includes(Buffer.from('private')),false);assert.throws(()=>encryptSnapshot({},{}));});
test('storage fails closed without configuration',()=>assert.equal(evidenceStore({}),undefined));
