import {describe,it,expect} from 'vitest';
import {tradingEvidenceReviewKey as key} from './tradingEvidenceReview';
const a={id:'a',document_type:'trading_profile',mime_type:'application/pdf'};
const b={id:'b',document_type:'photo_id',mime_type:'image/png'};
const base={applicationId:'app',version:2,documents:[a,b]};
describe('registration trading evidence attestation identity',()=>{
 it('binds to request, application, revision and evidence rather than row order',()=>{
  const k=key('request',base);
  expect(k).not.toBeNull();
  expect(key('request',{...base,documents:[b,a]})).toBe(k);
  expect(key('other',base)).not.toBe(k);
  expect(key('request',{...base,applicationId:'other'})).not.toBe(k);
  expect(key('request',{...base,version:3})).not.toBe(k);
  expect(key('request',{...base,documents:[{...a,id:'c'},b]})).not.toBe(k);
 });
 it('does not allow attestations without a valid existing trading evidence projection',()=>{
  for(const invalid of [{...base,documents:[]},{...base,documents:[b]},{...base,documents:[a,a]},{...base,version:0},{...base,documents:[{...a,mime_type:''}]}])expect(key('request',invalid)).toBeNull();
 });
 it('fails closed for malformed runtime evidence and whitespace-only identities',()=>{
  for(const invalid of [null,undefined,0,'unexpected',{}, {...a,id:' '},{...a,document_type:' '},{...a,mime_type:' '}]){
   expect(key('request',{...base,documents:[a,invalid] as unknown as typeof base.documents})).toBeNull();
  }
  expect(key('request',{...base,documents:[a,,b] as unknown as typeof base.documents})).toBeNull();
  expect(key(' ',base)).toBeNull();expect(key('request',{...base,applicationId:' '})).toBeNull();
 });
});
