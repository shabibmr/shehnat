import {describe,it,expect} from 'vitest';
import {decodeStaffIdentity,decodeStaffDirectory} from './staffIdentity';
const id='01900000-0000-7000-8000-000000000001';
const identity={id,email:'staff@example.invalid',username:null,displayName:null,roles:['reviewer'],roleNames:['reviewer']};
describe('staff identity response',()=>{
 it('preserves explicit missing name and actual roles',()=>expect(decodeStaffIdentity(identity,id)).toEqual(identity));
 it('rejects foreign identity or malformed roles',()=>{
  expect(()=>decodeStaffIdentity(identity,'other')).toThrow();
  expect(()=>decodeStaffIdentity({...identity,roles:[1]},id)).toThrow();
 });
 it('rejects inconsistent directory cursor',()=>{
  expect(()=>decodeStaffDirectory({items:[],hasMore:true,nextCursor:id})).toThrow();
 });
});
