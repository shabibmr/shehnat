import {describe,it,expect} from 'vitest';
import {validReason,validVersion,validName,validCategory,positiveExposure,settingExposure} from './masterPolicy';
describe('master-data validation',()=>{
 it('requires an audit reason and bounded version',()=>{
  expect(validReason(' ')).toBe(false);expect(validReason('x'.repeat(1001))).toBe(false);expect(validReason(' policy update ')).toBe(true);
  for(const v of [null,0,-1,1.2,'2',2147483648])expect(validVersion(v)).toBe(false);
  expect(validVersion(2)).toBe(true);
 });
 it('validates category codes, names, sorting and direct self-parenting',()=>{
  expect(validCategory('food','Food','0','')).toBe(true);
  for(const code of ['Food','a b','1food',''])expect(validCategory(code,'Food','0','')).toBe(false);
  expect(validCategory('food','Food','100001','')).toBe(false);
  expect(validCategory('food','Food','-1','')).toBe(false);
  expect(validCategory('food','Food','0','a','a')).toBe(false);
  expect(validName('   ',200)).toBe(false);expect(validName('x'.repeat(201),200)).toBe(false);
 });
 it('uses exact integer cents and refuses unsafe JSON numbers',()=>{
  expect(positiveExposure('123.45')).toBe('12345');
  expect(positiveExposure('9999999999999999.99')).toBe('999999999999999999');
  for(const v of ['0','-1','1.234','10000000000000000'])expect(positiveExposure(v)).toBeNull();
  expect(settingExposure(9007199254740992)).toBeNull();
  expect(settingExposure('9007199254740993')).toBe('9007199254740993');
 });
});
