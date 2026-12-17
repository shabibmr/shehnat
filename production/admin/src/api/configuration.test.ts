import {describe,it,expect} from 'vitest';
import {decodeCatalogue} from './configuration';
const row={id:'01900000-0000-7000-8000-000000000001',code:'rule',name:'Rule',revision:1,status:'approved',context:'v1',effective_from:'2099-01-01T00:00:00Z',effective_to:null};
const page=(...items:unknown[])=>({items,hasMore:false});
describe('read-only configuration catalogue',()=>{
 it('preserves recorded versions and dates without implying current financial approval',()=>expect(decodeCatalogue(page(row),'financial-rules').items[0]).toMatchObject({revision:1,status:'approved',effectiveFrom:row.effective_from,effectiveTo:null}));
 it('preserves unapproved drafts without an effective interval',()=>expect(decodeCatalogue(page({...row,status:'draft',effective_from:null}),'financial-rules').items[0]).toMatchObject({status:'draft',effectiveFrom:null}));
 it('refuses unknown or wrong-domain statuses, malformed revisions and unbounded pages',()=>{expect(()=>decodeCatalogue(page(row),'step-templates')).toThrow();expect(()=>decodeCatalogue(page({...row,revision:0}),'financial-rules')).toThrow();expect(()=>decodeCatalogue(page({...row,revision:2147483648}),'financial-rules')).toThrow();expect(()=>decodeCatalogue(page(...Array(101).fill(row)),'financial-rules')).toThrow();});
 it('rejects duplicate identities or code/revision and impossible pagination',()=>{
  expect(()=>decodeCatalogue(page(row,row),'financial-rules')).toThrow();
  expect(()=>decodeCatalogue(page(row,{...row,id:'01900000-0000-7000-8000-000000000002'}),'financial-rules')).toThrow();
  expect(()=>decodeCatalogue({items:[row],hasMore:true},'financial-rules')).toThrow();
  expect(()=>decodeCatalogue(page({...row,id:'not-a-uuid'}),'financial-rules')).toThrow();
 });
 it('rejects absent or contradictory effective intervals and dates on templates',()=>{
  for(const change of [{effective_from:null},{effective_from:'invalid'},{effective_to:'2098-01-01T00:00:00Z'},{effective_to:row.effective_from}])expect(()=>decodeCatalogue(page({...row,...change}),'financial-rules')).toThrow();
  expect(()=>decodeCatalogue(page({...row,status:'published'}),'approval-workflows')).toThrow();
  expect(decodeCatalogue(page({...row,status:'published',effective_from:null}),'approval-workflows').items[0]).toMatchObject({status:'published',effectiveFrom:null});
 });
});
