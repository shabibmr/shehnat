// Drafts are per verified staff identity and tab, not just per record.
import { useCallback, useEffect, useState, useContext, createContext } from 'react';
import { clearStoredDrafts, draftKey, forgetDraftOwner, isDraftOwner } from './draftStorage';

export const DraftOwnerContext=createContext<string|null>(null);
export function useDraft(key:string,initial=''):[string,(v:string)=>void,()=>void]{
 const owner=useContext(DraftOwnerContext);
 if(!owner)throw new Error('Drafts require verified staff');
 const storageKey=draftKey(owner,key);
 const [value,setValue]=useState<string>(()=>isDraftOwner(sessionStorage,owner)?sessionStorage.getItem(storageKey)??initial:initial);
 useEffect(()=>{
  if(!isDraftOwner(sessionStorage,owner))return;
  if(value===initial)sessionStorage.removeItem(storageKey);
  else sessionStorage.setItem(storageKey,value);
 },[owner,storageKey,value,initial]);
 const clear=useCallback(()=>{
  if(isDraftOwner(sessionStorage,owner))sessionStorage.removeItem(storageKey);
  setValue(initial);
 },[owner,storageKey,initial]);
 return [value,setValue,clear];
}
export function useClearDrafts(){
 const owner=useContext(DraftOwnerContext);
 return useCallback((prefix:string)=>{
  if(owner&&isDraftOwner(sessionStorage,owner))clearStoredDrafts(sessionStorage,owner+':'+prefix);
 },[owner]);
}
export function clearAllDrafts(){forgetDraftOwner(sessionStorage);}
