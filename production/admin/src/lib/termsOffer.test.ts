import {describe,it,expect} from 'vitest';
import {termsOfferBody} from './termsOffer';
describe('revised terms',()=>{
 it('keeps exact cents and review version',()=>expect(termsOfferBody(3,'20','95','0.01',' reason ')).toEqual({version:3,managerCapitalPct:20,investorProfitPct:95,minimumInvestmentCents:'1',reason:'reason'}));
 it('rejects values outside the existing contract',()=>{for(const input of ['0','1,2','1.234','100000000','-1'])expect(termsOfferBody(3,'20','95',input,'reason')).toBeNull();expect(termsOfferBody(3,'19','95','1','reason')).toBeNull();expect(termsOfferBody(3,'20','96','1','reason')).toBeNull();expect(termsOfferBody(0,'20','95','1','reason')).toBeNull();expect(termsOfferBody(3,'20','95','1',' ')).toBeNull();});
});
