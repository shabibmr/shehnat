import {describe,it,expect,vi,afterEach} from 'vitest';
import {cleanEvidenceVersion,evidenceMime,uploadOperationsEvidence} from './operationsEvidence';
import {invalidateApiSession,setTokenProvider} from './client';
const id='01900000-0000-7000-8000-000000000001',doc='01900000-0000-7000-8000-000000000002';
const file={name:'proof.pdf',size:3,type:'application/pdf',arrayBuffer:async()=>new Uint8Array([1,2,3]).buffer};
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null);});
describe('shipment-scoped operations evidence',()=>{
 it('rejects invalid metadata and non-clean or malformed receipts',()=>{
  expect(evidenceMime(file)).toBe('application/pdf');
  for(const f of [{...file,size:0},{...file,size:5242881},{...file,type:'text/plain'},{...file,name:''},{...file,name:'a'.repeat(201)}])expect(()=>evidenceMime(f)).toThrow();
  expect(cleanEvidenceVersion({documentVersionId:doc,scanStatus:'clean'})).toBe(doc);
  for(const receipt of [null,{documentVersionId:doc,scanStatus:'pending'},{documentVersionId:'bad',scanStatus:'clean'}])expect(()=>cleanEvidenceVersion(receipt)).toThrow();
 });
 it('uses the existing scoped upload contract for both evidence purposes',async()=>{
  const fetcher=vi.fn(async()=>new Response(JSON.stringify({documentVersionId:doc,scanStatus:'clean'}),{status:201}));vi.stubGlobal('fetch',fetcher);
  for(const kind of ['amendment_evidence','incident_evidence'] as const)expect(await uploadOperationsEvidence(id,kind,file)).toBe(doc);
  expect(fetcher).toHaveBeenCalledWith('/api/v1/shipments/'+id+'/sale-evidence',expect.objectContaining({method:'POST',body:JSON.stringify({documentType:'incident_evidence',filename:'proof.pdf',mimeType:'application/pdf',base64:'AQID'})}));
 });
 it('never uploads after staff session changes during file read or on mismatched byte count',async()=>{
  const fetcher=vi.fn();vi.stubGlobal('fetch',fetcher);
  await expect(uploadOperationsEvidence(id,'amendment_evidence',{...file,arrayBuffer:async()=>{invalidateApiSession();return file.arrayBuffer();}})).rejects.toThrow('session_changed');
  await expect(uploadOperationsEvidence(id,'incident_evidence',{...file,size:4})).rejects.toThrow();
  expect(fetcher).not.toHaveBeenCalled();
 });
});
