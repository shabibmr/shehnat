import {useState,useRef} from 'react';
import {draftKey,isDraftOwner} from './draftStorage';
import {decodeQueueIntent,type QueueIntent} from './treasuryQueueRecovery';
export function useTreasuryQueueRecovery(actor:string){
 const key=draftKey(actor,'treasury-queue-command');
 function read(){try{if(!isDraftOwner(sessionStorage,actor))throw Error('Staff session changed');const raw=sessionStorage.getItem(key);return {intent:raw===null?null:decodeQueueIntent(raw,actor),invalid:false};}catch{return {intent:null,invalid:true};}}
 const [initial]=useState(read),[pending,setPending]=useState<QueueIntent|null>(initial.intent),lock=useRef(false);
 function acquire(){if(lock.current||initial.invalid||pending||!isDraftOwner(sessionStorage,actor)||sessionStorage.getItem(key)!==null)throw Error('Unresolved Treasury queue command or changed session');lock.current=true;}
 function persist(intent:QueueIntent){if(!lock.current||!isDraftOwner(sessionStorage,actor)||sessionStorage.getItem(key)!==null)throw Error('Unresolved Treasury queue command or changed session');const raw=JSON.stringify(intent);decodeQueueIntent(raw,actor);sessionStorage.setItem(key,raw);setPending(intent);}
 function clear(intent:QueueIntent){if(!isDraftOwner(sessionStorage,actor)||sessionStorage.getItem(key)!==JSON.stringify(intent))throw Error('Saved command or staff session changed');sessionStorage.removeItem(key);setPending(null);}
 function release(){lock.current=false;}
 return {pending,invalid:initial.invalid,acquire,persist,clear,release};
}
