import {request} from './client';
export type CatalogueKind='financial-rules'|'approval-workflows'|'step-templates';
function object(v:unknown):Record<string,unknown>{if(!v||typeof v!=='object'||Array.isArray(v))throw Error('Invalid configuration response');return v as Record<string,unknown>;}
function text(v:unknown):string{if(typeof v!=='string')throw Error('Invalid configuration response');return v;}
function nullable(v:unknown){return v===null?null:text(v);}
export function decodeCatalogue(v:unknown,kind:CatalogueKind){
 const o=object(v);if(!Array.isArray(o.items)||o.items.length>100||typeof o.hasMore!=='boolean')throw Error('Invalid configuration response');
 const statuses=kind==='financial-rules'?['draft','approved','retired']:['draft','published','retired'];
 const items=o.items.map(x=>{const r=object(x),status=text(r.status),revision=r.revision;if(!statuses.includes(status)||typeof revision!=='number'||!Number.isSafeInteger(revision)||revision<1)throw Error('Invalid configuration revision');return {id:text(r.id),code:text(r.code),name:text(r.name),revision,status,context:nullable(r.context),effectiveFrom:nullable(r.effective_from),effectiveTo:nullable(r.effective_to)};});
 return {items,hasMore:o.hasMore};
}
export async function configurationCatalogue(kind:CatalogueKind,offset:number){return decodeCatalogue(await request<unknown>('GET',`/api/v1/staff/configuration/${kind}?offset=${offset}`),kind);}
