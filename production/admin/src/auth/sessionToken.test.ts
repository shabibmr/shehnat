import {describe,it,expect,vi} from 'vitest';
import {createTokenReader} from './sessionToken';
const now=1_800_000_000_000;
function user(age:number){
 return {getIdTokenResult:vi.fn(async()=>({token:'old',issuedAtTime:new Date(now-age*1000).toISOString()})),getIdToken:vi.fn(async(_force:boolean)=>'new')};
}
describe('staff token refresh',()=>{
 it('keeps a recent token and refreshes at 600 seconds',async()=>{
  const read=createTokenReader(()=>now);
  const fresh=user(599), boundary=user(600), stale=user(901);
  expect(await read(fresh)).toBe('old');
  expect(fresh.getIdToken).not.toHaveBeenCalled();
  expect(await read(boundary)).toBe('new');
  expect(boundary.getIdToken).toHaveBeenCalledWith(true);
  expect(await read(stale)).toBe('new');
 });
 it('refreshes malformed and excessively future issue dates',async()=>{
  const read=createTokenReader(()=>now), invalid=user(0), future=user(-31);
  invalid.getIdTokenResult.mockResolvedValue({token:'old',issuedAtTime:'invalid'});
  expect(await read(invalid)).toBe('new');
  expect(await read(future)).toBe('new');
 });
 it('coalesces overlapping refreshes for the same identity, not different users',async()=>{
  const read=createTokenReader(()=>now), a=user(601), b=user(601);
  let release!:(v:string)=>void;
  a.getIdToken.mockImplementation(()=>new Promise<string>(resolve=>{release=resolve}));
  const one=read(a),two=read(a),other=read(b);
  await Promise.resolve();
  expect(a.getIdToken).toHaveBeenCalledTimes(1);
  release('fresh');
  expect(await Promise.all([one,two,other])).toEqual(['fresh','fresh','new']);
 });
 it('propagates refresh failure without returning a stale token and permits retry',async()=>{
  const read=createTokenReader(()=>now), a=user(601);
  a.getIdToken.mockRejectedValueOnce(new Error('offline'));
  await expect(read(a)).rejects.toThrow('offline');
  expect(await read(a)).toBe('new');
 });
});
