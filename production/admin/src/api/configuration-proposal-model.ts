// UI boundary for recorded proposals only. Never grants review or publication authority.
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const keys=['shareholderShareBps','waiverStandInBps'] as const;
type Key=typeof keys[number];
function invalid():never{throw Error('Invalid financial configuration response');}
function object(v:unknown):Record<string,unknown>{if(!v||typeof v!=='object'||Array.isArray(v))return invalid();return v as Record<string,unknown>;}
function id(v:unknown){if(typeof v!=='string'||!uuid.test(v))return invalid();return v.toLowerCase();}
function nullableId(v:unknown){return v===null?null:id(v);}
function integer(v:unknown,min:number,max=2147483647){if(typeof v!=='number'||!Number.isInteger(v)||v<min||v>max)return invalid();return v;}
function text(v:unknown){if(typeof v!=='string'||!v.trim()||v.length>1000)return invalid();return v;}
function instant(v:unknown){const s=text(v);if(!/T.*(?:Z|[+-]\d{2}:\d{2})$/.test(s)||!Number.isFinite(Date.parse(s)))return invalid();return s;}
function settings(v:unknown){const r=object(v);const shareholderShareBps=integer(r.shareholderShareBps,0,10000),waiverStandInBps=integer(r.waiverStandInBps,1,10000),reserveShareBps=integer(r.reserveShareBps,0,10000);if(shareholderShareBps+reserveShareBps!==10000)return invalid();return {shareholderShareBps,waiverStandInBps,reserveShareBps};}
function baseline(v:unknown){const r=object(v);return {id:id(r.id),revision:integer(r.revision,1),settings:settings(r.settings)};}
export type ProposalBaseline=ReturnType<typeof baseline>;
export function decodeProposalBaseline(v:unknown){const r=object(v);if(r.publicationAuthority!==false)return invalid();if(r.baseline===null){if(r.reason!=='no_approved_rule'&&r.reason!=='ambiguous_approved_rule'&&r.reason!=='unsupported_rule_parameters')return invalid();return {baseline:null,reason:r.reason};}if(r.reason!==null)return invalid();return {baseline:baseline(r.baseline),reason:null};}
function historyItem(v:unknown){const r=object(v);if(r.publicationAuthority!==false||r.executionAuthority!==false)return invalid();const proposalId=id(r.id),revision=integer(r.revision,1),proposerId=id(r.proposerId),supersedesId=nullableId(r.supersedesId),correctionId=nullableId(r.correctionId),before=settings(r.before),after=settings(r.after);
 if((revision===1)!==(supersedesId===null)||proposalId===supersedesId||proposalId===correctionId||!Array.isArray(r.changes))return invalid();
 const expected=keys.filter(k=>before[k]!==after[k]);if(!expected.length||r.changes.length!==expected.length)return invalid();
 const changes=r.changes.map((raw,i)=>{const d=object(raw),key=expected[i];if(!key||d.key!==key||d.before!==before[key]||d.after!==after[key])return invalid();return {key,before:before[key],after:after[key]};});
 let review=null;if(r.review!==null){const d=object(r.review),reviewerId=id(d.reviewerId);if(reviewerId===proposerId||d.proposalRevision!==revision||(d.decision!=='approve'&&d.decision!=='return'&&d.decision!=='reject'))return invalid();review={id:id(d.id),reviewerId,decision:d.decision,reason:text(d.reason),createdAt:instant(d.createdAt)};}
 if(correctionId!==null&&review?.decision!=='return')return invalid();
 return {id:proposalId,revision,proposerId,baseId:id(r.baseId),baseRevision:integer(r.baseRevision,1),supersedesId,correctionId,before,after,changes,reason:text(r.reason),createdAt:instant(r.createdAt),review};}
export function decodeProposalPage(v:unknown,after:string|null,limit:number){const r=object(v);integer(limit,1,100);if(!Array.isArray(r.items)||r.items.length>limit)return invalid();const items=r.items.map(historyItem);let previous=nullableId(after);for(const p of items){if(previous!==null&&p.id<=previous)return invalid();previous=p.id;}const nextCursor=nullableId(r.nextCursor);if(nextCursor!==null&&(items.length!==limit||nextCursor!==items.at(-1)?.id))return invalid();return {items,nextCursor};}
export function decodeProposalReceipt(v:unknown){const r=object(v);if(r.executionAuthority!==false)return invalid();return {id:id(r.id),revision:integer(r.revision,1)};}
export type ProposalIntent={requestId:string;baseId:string;baseRevision:number;changes:Partial<Record<Key,number>>;reason:string;supersedesId:string|null};
export function buildProposalIntent(base:ProposalBaseline,requestId:string,share:string,waiver:string,reason:string,supersedesId:string|null=null):ProposalIntent|null{
 if(!uuid.test(requestId)||!reason.trim()||reason.length>1000||!/^(0|[1-9][0-9]{0,4})$/.test(share)||!/^[1-9][0-9]{0,4}$/.test(waiver))return null;
 const s=Number(share),w=Number(waiver);if(s>10000||w>10000)return null;
 const changes:ProposalIntent['changes']={};if(s!==base.settings.shareholderShareBps)changes.shareholderShareBps=s;if(w!==base.settings.waiverStandInBps)changes.waiverStandInBps=w;if(!Object.keys(changes).length)return null;
 return {requestId:id(requestId),baseId:base.id,baseRevision:base.revision,changes,reason:reason.trim(),supersedesId:nullableId(supersedesId)};
}
