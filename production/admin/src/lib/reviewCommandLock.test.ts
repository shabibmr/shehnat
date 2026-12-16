import {describe,it,expect,vi} from 'vitest';
import {createReviewCommandLock} from './reviewCommandLock';

describe('listing review command exclusion',()=>{
 it('rejects a competing command instead of queuing it until the version is stale',async()=>{
  const states:boolean[]=[];
  const lock=createReviewCommandLock(busy=>states.push(busy));
  let finish!:()=>void;
  const reconciliation=new Promise<void>(resolve=>{finish=resolve;});
  const first=lock.run(async()=>{await reconciliation;return 'receipt';});
  const competing=vi.fn(async()=> 'unexpected');
  await expect(lock.run(competing)).rejects.toMatchObject({code:'review_command_busy'});
  expect(competing).not.toHaveBeenCalled();
  expect(states).toEqual([true]);
  finish();
  await expect(first).resolves.toBe('receipt');
  expect(states).toEqual([true,false]);
  await expect(lock.run(competing)).resolves.toBe('unexpected');
  expect(competing).toHaveBeenCalledTimes(1);
  expect(states).toEqual([true,false,true,false]);
 });
 it('releases after a failure without replaying the failed command',async()=>{
  const states:boolean[]=[];
  const lock=createReviewCommandLock(busy=>states.push(busy));
  const fail=vi.fn(async()=>{throw new Error('uncertain response');});
  await expect(lock.run(fail)).rejects.toThrow('uncertain response');
  expect(fail).toHaveBeenCalledTimes(1);
  await expect(lock.run(async()=>42)).resolves.toBe(42);
  expect(states).toEqual([true,false,true,false]);
 });
});
