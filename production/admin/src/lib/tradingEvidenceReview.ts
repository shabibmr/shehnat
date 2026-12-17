type Evidence = {id:string;document_type:string;mime_type:string};
type Review = {applicationId:string;version:number;documents:Evidence[]};

/** Local attestation identity only; the server remains authoritative. */
export function tradingEvidenceReviewKey(requestId:string,review:Review|undefined):string|null {
 if(!requestId||!review||!review.applicationId||!Number.isSafeInteger(review.version)||review.version<1||!Array.isArray(review.documents))return null;
 if(!review.documents.some(d=>d.document_type==='trading_profile'))return null;
 if(review.documents.some(d=>!d.id||!d.document_type||!d.mime_type))return null;
 const evidence=review.documents.map(d=>JSON.stringify([d.id,d.document_type,d.mime_type])).sort();
 if(new Set(review.documents.map(d=>d.id)).size!==review.documents.length)return null;
 return JSON.stringify([requestId,review.applicationId,review.version,evidence]);
}
