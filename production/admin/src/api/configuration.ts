import {request} from './client';
export type CatalogueKind='financial-rules'|'approval-workflows'|'step-templates';
function invalid():never{throw Error('Invalid configuration response');}
function object(v:unknown):Record<string,unknown>{if(!v||typeof v!=='object'||Array.isArray(v))return invalid();return v as Record<string,unknown>;}
function text(v:unknown):string{if(typeof v!=='string')return invalid();return v;}
function nullable(v:unknown){return v===null?null:text(v);}
function instant(v:unknown){const s=nullable(v);if(s!==null&&(!/T.*(?:Z|[+-]\d{2}:\d{2})$/i.test(s)||!Number.isFinite(Date.parse(s))))return invalid();return s;}
export function decodeCatalogue(v:unknown,kind:CatalogueKind){
 const o=object(v);if(!Array.isArray(o.items)||o.items.length>100||typeof o.hasMore!=='boolean'||(o.hasMore&&o.items.length!==100))return invalid();
 const statuses=kind==='financial-rules'?['draft','approved','retired']:['draft','published','retired'];
 const ids=new Set<string>(),versions=new Set<string>();
 const items=o.items.map(x=>{
  const r=object(x),status=text(r.status),revision=r.revision,id=text(r.id),code=text(r.code),name=text(r.name);
  if(!statuses.includes(status)||typeof revision!=='number'||!Number.isInteger(revision)||revision<1||revision>2147483647||!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(id))return invalid();
  const key=JSON.stringify([code,revision]);if(ids.has(id.toLowerCase())||versions.has(key))return invalid();ids.add(id.toLowerCase());versions.add(key);
  const effectiveFrom=instant(r.effective_from),effectiveTo=instant(r.effective_to),context=nullable(r.context);
  if(kind==='financial-rules'){
   if((status!=='draft'&&effectiveFrom===null)||(effectiveTo!==null&&(effectiveFrom===null||Date.parse(effectiveTo)<=Date.parse(effectiveFrom))))return invalid();
  }else if(effectiveFrom!==null||effectiveTo!==null)return invalid();
  return {id,code,name,revision,status,context,effectiveFrom,effectiveTo};
 });
 return {items,hasMore:o.hasMore};
}
export async function configurationCatalogue(kind:CatalogueKind,offset:number){return decodeCatalogue(await request<unknown>('GET',`/api/v1/staff/configuration/${kind}?offset=${offset}`),kind);}
