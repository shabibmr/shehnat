const extensions:Record<string,string>={'application/pdf':'pdf','image/jpeg':'jpg','image/png':'png'};
export function evidenceFilename(mime:string){const ext=extensions[mime];if(!ext)throw new Error('Unsupported evidence format.');return 'listing-evidence.'+ext;}
export async function downloadEvidence(load:()=>Promise<Blob>,mime:string){
 const filename=evidenceFilename(mime);
 const blob=await load();
 if(blob.type!==mime||blob.size<1||blob.size>5242880)throw new Error('Unexpected evidence response.');
 const url=URL.createObjectURL(blob);
 const anchor=document.createElement('a');
 try{anchor.href=url;anchor.download=filename;anchor.rel='noopener noreferrer';document.body.appendChild(anchor);anchor.click();}
 finally{anchor.remove();setTimeout(()=>URL.revokeObjectURL(url),1000);}
}
