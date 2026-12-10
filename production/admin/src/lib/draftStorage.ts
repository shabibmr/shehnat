const PREFIX='shehnat.admin.draft.';
const OWNER='shehnat.admin.draftOwner';
type StorageLike=Pick<Storage,'length'|'key'|'getItem'|'setItem'|'removeItem'>;
export function clearStoredDrafts(storage:StorageLike,prefix=''){
 for(let i=storage.length-1;i>=0;i--){
  const k=storage.key(i);
  if(k?.startsWith(PREFIX+prefix))storage.removeItem(k);
 }
}
export function bindDraftOwner(storage:StorageLike,owner:string){
 if(storage.getItem(OWNER)!==owner){
  clearStoredDrafts(storage);
  storage.setItem(OWNER,owner);
 }
}
export function forgetDraftOwner(storage:StorageLike){
 clearStoredDrafts(storage);
 storage.removeItem(OWNER);
}
export function draftKey(owner:string,key:string){return PREFIX+owner+':'+key;}
export function isDraftOwner(storage:StorageLike,owner:string){return storage.getItem(OWNER)===owner;}
