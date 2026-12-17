export const proofTypes=['application/pdf','image/jpeg','image/png'] as const;
export type ProofType=(typeof proofTypes)[number];
export const isProofType=(v:string):v is ProofType=>(proofTypes as readonly string[]).includes(v);

export async function base64(file:File){
 const bytes=new Uint8Array(await file.arrayBuffer());
 let text='';
 for(let i=0;i<bytes.length;i+=0x8000)text+=String.fromCharCode(...bytes.subarray(i,i+0x8000));
 return btoa(text);
}
export const validProof=(file:File|null)=>!!file&&isProofType(file.type)&&file.size>0&&file.size<=5*1024*1024;
