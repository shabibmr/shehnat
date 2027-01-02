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
 it('takes who can be managed from the server',()=>{
  const row={id,email:'staff@example.invalid',username:null,display_name:null,status:'active',version:1,roles:['reviewer']};
  expect(decodeStaffDirectory({items:[{...row,can_manage:false}],hasMore:false,nextCursor:null}).items[0]?.canManage).toBe(false);
  expect(()=>decodeStaffDirectory({items:[row],hasMore:false,nextCursor:null})).toThrow();
 });
 it('rejects inconsistent directory cursor',()=>{
  expect(()=>decodeStaffDirectory({items:[],hasMore:true,nextCursor:id})).toThrow();
 });
});
