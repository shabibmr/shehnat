// Development contract for immutable proposal history; no network call or authority.
const uuidPattern=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const editable=['shareholderShareBps','waiverStandInBps'] as const;
function invalid():never{throw Error('Invalid configuration proposal history');}
function shape(v:unknown,keys:readonly string[],optional=false):Record<string,unknown>{
 if(!v||typeof v!=='object'||Array.isArray(v)||Object.getPrototypeOf(v)!==Object.prototype)return invalid();
 const r=v as Record<string,unknown>;
 if(Reflect.ownKeys(r).some(k=>typeof k!=='string'||!keys.includes(k))||(!optional&&keys.some(k=>!Object.hasOwn(r,k))))return invalid();
 return r;
}
function id(v:unknown){if(typeof v!=='string'||!uuidPattern.test(v))return invalid();return v.toLowerCase();}
function nullableId(v:unknown){return v===null?null:id(v);}
function integer(v:unknown,min:number,max=2147483647){if(typeof v!=='number'||!Number.isSafeInteger(v)||v<min||v>max)return invalid();return v;}
function reason(v:unknown){if(typeof v!=='string'||!v.trim()||v.length>1000)return invalid();return v;}
function instant(v:unknown){if(typeof v!=='string'||!/^\d{4}-\d{2}-\d{2}T.*(?:Z|[+-]\d{2}:\d{2})$/.test(v)||!Number.isFinite(Date.parse(v)))return invalid();return v;}
function settings(v:unknown){const r=shape(v,[...editable,'reserveShareBps']);const share=integer(r.shareholderShareBps,0,10000),waiver=integer(r.waiverStandInBps,1,10000),reserve=integer(r.reserveShareBps,0,10000);if(share+reserve!==10000)return invalid();return {shareholderShareBps:share,waiverStandInBps:waiver,reserveShareBps:reserve};}
function item(v:unknown){
 const r=shape(v,['id','revision','proposerId','baseId','baseRevision','supersedesId','changes','before','after','reason','createdAt','executionAuthority','review','correctionId','publicationAuthority']);
 if(r.executionAuthority!==false||r.publicationAuthority!==false)return invalid();
 const proposalId=id(r.id),revision=integer(r.revision,1),proposerId=id(r.proposerId),baseId=id(r.baseId),baseRevision=integer(r.baseRevision,1),supersedesId=nullableId(r.supersedesId),correctionId=nullableId(r.correctionId);
 if((revision===1)!==(supersedesId===null)||supersedesId===proposalId||correctionId===proposalId||(supersedesId!==null&&supersedesId===correctionId))return invalid();
 const before=settings(r.before),after=settings(r.after),patch=shape(r.changes,editable,true);
 if(!Object.keys(patch).length||editable.every(k=>before[k]===after[k]))return invalid();
 for(const k of editable){if(Object.hasOwn(patch,k)){if(integer(patch[k],k==='waiverStandInBps'?1:0,10000)!==after[k])return invalid();}else if(before[k]!==after[k])return invalid();}
 const changes=editable.filter(k=>before[k]!==after[k]).map(key=>({key,before:before[key],after:after[key]}));
 let review=null;
 if(r.review!==null){const d=shape(r.review,['id','reviewerId','proposalRevision','decision','reason','createdAt']);const reviewerId=id(d.reviewerId);if(reviewerId===proposerId||integer(d.proposalRevision,1)!==revision||(d.decision!=='approve'&&d.decision!=='reject'&&d.decision!=='return'))return invalid();review={id:id(d.id),reviewerId,proposalRevision:revision,decision:d.decision,reason:reason(d.reason),createdAt:instant(d.createdAt)};}
 if(correctionId!==null&&review?.decision!=='return')return invalid();
 return {id:proposalId,revision,proposerId,baseId,baseRevision,supersedesId,correctionId,before,after,changes,reason:reason(r.reason),createdAt:instant(r.createdAt),review,executionAuthority:false as const,publicationAuthority:false as const};
}
export function decodeConfigurationProposalHistory(v:unknown,after:string|null,limit:number){
 integer(limit,1,100);const cursor=nullableId(after),r=shape(v,['items','nextCursor']);
 if(!Array.isArray(r.items)||r.items.length>limit)return invalid();
 const items=r.items.map(item);let previous=cursor;const reviewIds=new Set<string>();
 for(const p of items){if(previous!==null&&p.id<=previous)return invalid();previous=p.id;if(p.review){if(reviewIds.has(p.review.id))return invalid();reviewIds.add(p.review.id);}}
 const nextCursor=nullableId(r.nextCursor);
 if(nextCursor!==null&&(items.length!==limit||nextCursor!==items.at(-1)?.id))return invalid();
 return {items,nextCursor};
}
