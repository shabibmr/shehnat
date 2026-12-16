import {describe,it,expect} from 'vitest';
import {decodeCatalogue} from './configuration';
const row={id:'r',code:'rule',name:'Rule',revision:1,status:'approved',context:'v1',effective_from:null,effective_to:null};
describe('read-only configuration catalogue',()=>{
 it('preserves explicit versions and nullable effective dates',()=>expect(decodeCatalogue({items:[row],hasMore:false},'financial-rules').items[0]).toMatchObject({revision:1,status:'approved',effectiveFrom:null}));
 it('refuses unknown or wrong-domain statuses, malformed revisions and unbounded pages',()=>{expect(()=>decodeCatalogue({items:[row],hasMore:false},'step-templates')).toThrow();expect(()=>decodeCatalogue({items:[{...row,revision:0}],hasMore:false},'financial-rules')).toThrow();expect(()=>decodeCatalogue({items:Array(101).fill(row),hasMore:false},'financial-rules')).toThrow();});
});
