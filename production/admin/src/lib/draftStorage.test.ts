import {describe,it,expect} from 'vitest';
import {bindDraftOwner,draftKey,forgetDraftOwner,isDraftOwner} from './draftStorage';
function store(){
 const map=new Map<string,string>();
 return {get length(){return map.size},key:(i:number)=>[...map.keys()][i]??null,getItem:(k:string)=>map.get(k)??null,setItem:(k:string,v:string)=>{map.set(k,v)},removeItem:(k:string)=>{map.delete(k)}};
}
describe('staff draft isolation',()=>{
 it('removes legacy and previous owner drafts, preserves same owner recovery',()=>{
  const s=store();s.setItem('shehnat.admin.draft.old','legacy');
  bindDraftOwner(s,'staff-a');expect(s.getItem('shehnat.admin.draft.old')).toBeNull();
  s.setItem(draftKey('staff-a','review'),'private note');
  bindDraftOwner(s,'staff-a');expect(s.getItem(draftKey('staff-a','review'))).toBe('private note');
  bindDraftOwner(s,'staff-b');expect(s.getItem(draftKey('staff-a','review'))).toBeNull();
  expect(isDraftOwner(s,'staff-a')).toBe(false);
  s.setItem(draftKey('staff-b','review'),'new note');
  forgetDraftOwner(s);expect(s.getItem(draftKey('staff-b','review'))).toBeNull();
 });
});
