type Evidence = {id:string;document_type:string;mime_type:string};
type Review = {applicationId:string;version:number;documents:Evidence[]};
const nonblank=(v:unknown):v is string=>typeof v==='string'&&v.trim().length>0;
function isEvidence(v:unknown):v is Evidence {
 if(!v||typeof v!=='object'||Array.isArray(v))return false;
 const d=v as Partial<Evidence>;
 return nonblank(d.id)&&nonblank(d.document_type)&&nonblank(d.mime_type);
}

/** Local attestation identity only; the server remains authoritative. */
export function tradingEvidenceReviewKey(requestId:string,review:Review|undefined):string|null {
 if(!nonblank(requestId)||!review||!nonblank(review.applicationId)||!Number.isSafeInteger(review.version)||review.version<1||!Array.isArray(review.documents))return null;
 if(!Array.from(review.documents).every(isEvidence)||!review.documents.some(d=>d.document_type==='trading_profile'))return null;
 const evidence=review.documents.map(d=>JSON.stringify([d.id,d.document_type,d.mime_type])).sort();
 if(new Set(review.documents.map(d=>d.id)).size!==review.documents.length)return null;
 return JSON.stringify([requestId,review.applicationId,review.version,evidence]);
}
