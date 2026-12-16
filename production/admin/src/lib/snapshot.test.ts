import {describe,it,expect} from 'vitest';
import {snapshotText,snapshotNumber} from './snapshot';
describe('historical review snapshot display',()=>{
 it('does not cast malformed or nested values to text or numbers',()=>{
  expect(snapshotText({name:'test'})).toBeUndefined();expect(snapshotText(123)).toBeUndefined();
  expect(snapshotText('historical')).toBe('historical');expect(snapshotText('')).toBe('');
  expect(snapshotNumber('5')).toBeUndefined();expect(snapshotNumber(NaN)).toBeUndefined();
  expect(snapshotNumber(Infinity)).toBeUndefined();expect(snapshotNumber(0)).toBe(0);
 });
});
