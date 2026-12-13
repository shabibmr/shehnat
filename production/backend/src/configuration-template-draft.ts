// CFG-04/06 candidate contract for template drafts. Not a publication authority.
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
function fail():never{throw Error('Invalid configuration template draft');}
function shape(v:unknown,keys:readonly string[]):Record<string,unknown>{
 if(!v||typeof v!=='object'||Array.isArray(v)||Object.getPrototypeOf(v)!==Object.prototype)return fail();
 const r=v as Record<string,unknown>;
 if(Reflect.ownKeys(r).length!==keys.length||keys.some(k=>!Object.hasOwn(r,k)))return fail();
 return r;
}
function id(v:unknown){if(typeof v!=='string'||!uuid.test(v))return fail();return v.toLowerCase();}
function text(v:unknown,max:number,normalize=true){if(typeof v!=='string'||!v.trim()||v.length>max)return fail();return normalize?v.trim():v;}
function code(v:unknown){if(typeof v!=='string'||!/^[a-z][a-z0-9_-]{0,79}$/.test(v))return fail();return v;}
function integer(v:unknown,min:number,max=2147483647){if(typeof v!=='number'||!Number.isSafeInteger(v)||v<min||v>max)return fail();return v;}
function bool(v:unknown){if(typeof v!=='boolean')return fail();return v;}
function kind(v:unknown):'workflow'|'step'{if(v!=='workflow'&&v!=='step')return fail();return v;}
function subject(v:unknown,k:'workflow'|'step'){if(k==='workflow')return text(v,80);if(v!==null)return fail();return null;}
function items(v:unknown,k:'workflow'|'step',forSave:boolean){
 if(!Array.isArray(v)||v.length>100||(forSave&&v.length===0))return fail();
 return v.map((x,i)=>{
  const fields=k==='workflow'?['sequence','name','roleId','permissionId','requiredApprovals','makerChecker','allowOwnerOverride']:['sequence','name','plannedDurationDays','stageId','verificationRequired'];
  const r=shape(x,fields),sequence=integer(r.sequence,1),name=text(r.name,150,forSave);
  if(forSave&&sequence!==i+1)return fail();
  if(i>0&&sequence<=integer((v[i-1] as Record<string,unknown>).sequence,1))return fail();
  if(k==='workflow'){
   const makerChecker=bool(r.makerChecker);if(forSave&&!makerChecker)return fail();
   return {sequence,name,roleId:id(r.roleId),permissionId:id(r.permissionId),requiredApprovals:integer(r.requiredApprovals,1,20),makerChecker,allowOwnerOverride:bool(r.allowOwnerOverride)};
  }
  return {sequence,name,plannedDurationDays:integer(r.plannedDurationDays,0),stageId:r.stageId===null?null:id(r.stageId),verificationRequired:bool(r.verificationRequired)};
 });
}
export function decodeTemplateSnapshot(v:unknown){
 const r=shape(v,['kind','id','code','revision','name','status','subjectType','items','publicationAuthority']);
 const k=kind(r.kind);if(r.publicationAuthority!==false||(r.status!=='draft'&&r.status!=='published'&&r.status!=='retired'))return fail();
 return {kind:k,id:id(r.id),code:code(r.code),revision:integer(r.revision,1),name:text(r.name,150,false),status:r.status,subjectType:subject(r.subjectType,k),items:items(r.items,k,false),publicationAuthority:false as const};
}
/** Bind a full expected snapshot rather than just the last revision number.
 * The database must still authorize the actor, validate current roles/stages,
 * compare the exact persisted snapshot and serialize concurrent writers.
 */
export function prepareTemplateDraft(v:unknown){
 const r=shape(v,['requestId','kind','code','name','subjectType','expected','items','reason']);
 const k=kind(r.kind),c=code(r.code),s=subject(r.subjectType,k),name=text(r.name,150),nextItems=items(r.items,k,true);
 const expected=r.expected===null?null:decodeTemplateSnapshot(r.expected);
 if(expected&&(expected.kind!==k||expected.code!==c||expected.subjectType!==s))return fail();
 if(expected&&expected.name===name&&JSON.stringify(expected.items)===JSON.stringify(nextItems))return fail();
 return {requestId:id(r.requestId),kind:k,code:c,name,subjectType:s,expected,items:nextItems,reason:text(r.reason,1000)};
}

export type TemplateSnapshot=ReturnType<typeof decodeTemplateSnapshot>;
export type TemplateDraft=ReturnType<typeof prepareTemplateDraft>;
export type TemplateItem=TemplateSnapshot['items'][number];
export function decodeTemplateOptions(v:unknown){
 const r=shape(v,['rolePermissions','stages','subjects','publicationAuthority']);
 if(r.publicationAuthority!==false||!Array.isArray(r.rolePermissions)||r.rolePermissions.length>5000||!Array.isArray(r.stages)||r.stages.length>5||!Array.isArray(r.subjects)||r.subjects.length>100)return fail();
 const pairs=new Set<string>(),stageIds=new Set<string>(),stageNumbers=new Set<number>(),subjects=new Set<string>();
 const rolePermissions=r.rolePermissions.map(v=>{const x=shape(v,['roleId','roleName','permissionId','permissionName']);const roleId=id(x.roleId),permissionId=id(x.permissionId),key=roleId+':'+permissionId;if(pairs.has(key))return fail();pairs.add(key);return {roleId,roleName:text(x.roleName,100,false),permissionId,permissionName:text(x.permissionName,150,false)};});
 const stages=r.stages.map(v=>{const x=shape(v,['id','number','name']);const stageId=id(x.id),number=integer(x.number,1,5);if(stageIds.has(stageId)||stageNumbers.has(number))return fail();stageIds.add(stageId);stageNumbers.add(number);return {id:stageId,number,name:text(x.name,150,false)};});
 for(const value of r.subjects){const s=text(value,80,false);if(subjects.has(s))return fail();subjects.add(s);}
 return {rolePermissions,stages,subjects:[...subjects],publicationAuthority:false as const};
}
export type TemplateOptions=ReturnType<typeof decodeTemplateOptions>;
export function validateTemplateOptions(command:TemplateDraft,options:TemplateOptions){
 if(command.kind==='workflow'&&(!command.subjectType||!options.subjects.includes(command.subjectType)))return fail();
 for(const item of command.items){if('roleId' in item){if(!options.rolePermissions.some(p=>p.roleId===item.roleId&&p.permissionId===item.permissionId))return fail();}else if(item.stageId!==null&&!options.stages.some(s=>s.id===item.stageId))return fail();}
 return command;
}
export function bindTemplateReceipt(command:TemplateDraft,raw:unknown){
 const v=decodeTemplateSnapshot(raw);
 if(v.kind!==command.kind||v.code!==command.code||v.name!==command.name||v.subjectType!==command.subjectType||v.status!=='draft'||v.revision!==(command.expected?.revision??0)+1||v.id===command.expected?.id||JSON.stringify(v.items)!==JSON.stringify(command.items))return fail();
 return v;
}
