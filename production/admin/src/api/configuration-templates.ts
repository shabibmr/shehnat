import {decodeCommandOutcome} from '../lib/configuration-command-outcome';
import {request} from './client';
import {decodeTemplateOptions,decodeTemplateSnapshot,bindTemplateReceipt,type TemplateDraft} from '../lib/configuration-template-draft';
const root='/api/v1/staff/configuration/templates';
export async function templateOptions(){return decodeTemplateOptions(await request<unknown>('GET',root+'/options'));}
export async function templateSnapshot(kind:'workflow'|'step',id:string){const v=decodeTemplateSnapshot(await request<unknown>('GET',root+'/'+kind+'/'+encodeURIComponent(id)));if(v.kind!==kind||v.id!==id.toLowerCase())throw Error('Unexpected template revision');return v;}
export async function saveTemplateDraft(command:TemplateDraft){return bindTemplateReceipt(command,await request<unknown>('POST',root+'/drafts',command));}

export async function reconcileTemplateDraft(command:TemplateDraft){return decodeCommandOutcome(await request<unknown>('POST',root+'/reconcile',command),raw=>bindTemplateReceipt(command,raw));}
