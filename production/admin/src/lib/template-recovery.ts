import {draftKey,isDraftOwner} from './draftStorage.js';
import {prepareTemplateDraft,bindTemplateReceipt,type TemplateDraft} from './configuration-template-draft.js';
type Store=Pick<Storage,'length'|'key'|'getItem'|'setItem'|'removeItem'>;
const key='configuration:template:pending';
function requireOwner(s:Store,owner:string){if(!isDraftOwner(s,owner))throw Error('Template session changed');}
export function loadTemplateIntent(s:Store,owner:string){requireOwner(s,owner);const raw=s.getItem(draftKey(owner,key));return raw===null?null:prepareTemplateDraft(JSON.parse(raw));}
export function saveTemplateIntent(s:Store,owner:string,command:TemplateDraft){
 const next=prepareTemplateDraft(command),existing=loadTemplateIntent(s,owner);
 if(existing&&JSON.stringify(existing)!==JSON.stringify(next))throw Error('Unresolved template request');
 const encoded=JSON.stringify(next);s.setItem(draftKey(owner,key),encoded);
 if(s.getItem(draftKey(owner,key))!==encoded)throw Error('Template request was not retained');return next;
}
export function clearTemplateIntent(s:Store,owner:string,command:TemplateDraft,receipt:unknown){
 const existing=loadTemplateIntent(s,owner);if(!existing||JSON.stringify(existing)!==JSON.stringify(prepareTemplateDraft(command)))throw Error('Unresolved template request');
 const result=bindTemplateReceipt(existing,receipt);s.removeItem(draftKey(owner,key));if(s.getItem(draftKey(owner,key))!==null)throw Error('Template request was not cleared');return result;
}
