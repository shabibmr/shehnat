import {afterEach,describe,expect,it,vi} from 'vitest';
import {decodeAssignees,decodeStepEvidence,decodeStepReceipt,decodeSavedStepUpload,sameStepUpload,uploadStepEvidence} from './stepOperations';
import {invalidateApiSession,setTokenProvider} from './client';
const shipmentId='01900000-0000-7000-8000-000000000001',stepId='01900000-0000-7000-8000-000000000002',doc='01900000-0000-7000-8000-000000000003',key='01900000-0000-7000-8000-000000000004',scope={shipmentId,stepId,planRevision:2,executionVersion:3};
afterEach(()=>{vi.unstubAllGlobals();setTokenProvider(async()=>null)});
describe('scoped Step operations',()=>{
 it('rejects foreign or stale responses and contradictory assignment eligibility',()=>{const body={...scope,ownerKind:'operations',currentAssignee:null,canClear:false,items:[{id:doc,displayName:null}],hasMore:false};expect(decodeAssignees(body,scope).items[0]?.id).toBe(doc);expect(()=>decodeAssignees({...body,stepId:doc},scope)).toThrow();expect(()=>decodeAssignees({...body,canClear:true},scope)).toThrow();expect(()=>decodeAssignees({...body,items:[...body.items,...body.items]},scope)).toThrow()});
 it('requires exact Step requirements, type and clean receipt scope',()=>{const body={...scope,requirements:[{documentType:'inspection',required:true}],items:[{documentVersionId:doc,documentType:'inspection',filename:'test.pdf',mimeType:'application/pdf',sizeBytes:'5',uploadedAt:'2026-12-12T00:00:00Z'}],hasMore:false};expect(decodeStepEvidence(body,scope).items[0]?.documentVersionId).toBe(doc);expect(()=>decodeStepEvidence({...body,items:[{...body.items[0],documentType:'other'}]},scope)).toThrow();expect(()=>decodeStepReceipt({...scope,documentType:'inspection',documentVersionId:doc,scanStatus:'pending',replayed:false},scope,'inspection')).toThrow()});
 it('reuses the same upload request key and stops after session revocation',async()=>{const file={name:'test.pdf',type:'application/pdf',size:3,arrayBuffer:async()=>new Uint8Array([1,2,3]).buffer};const f=vi.fn(async()=>Response.json({...scope,documentType:'inspection',documentVersionId:doc,scanStatus:'clean',replayed:true}));vi.stubGlobal('fetch',f);await uploadStepEvidence(scope,'inspection',key,file);await uploadStepEvidence(scope,'inspection',key,file);expect(f.mock.calls[0]).toEqual(f.mock.calls[1]);await expect(uploadStepEvidence(scope,'inspection',key,{...file,arrayBuffer:async()=>{invalidateApiSession();return file.arrayBuffer()}})).rejects.toThrow('session_changed');expect(f).toHaveBeenCalledTimes(2)});
});

it('persists only a content-bound scoped request before sending and refuses a changed recovery file',async()=>{
 const file={name:'test.pdf',type:'application/pdf',size:3,arrayBuffer:async()=>new Uint8Array([1,2,3]).buffer};
 const fetcher=vi.fn(async()=>Response.json({...scope,documentType:'inspection',documentVersionId:doc,scanStatus:'clean',replayed:false}));vi.stubGlobal('fetch',fetcher);
 let saved:Parameters<typeof sameStepUpload>[0]|undefined;
 await uploadStepEvidence(scope,'inspection',key,file,value=>{expect(fetcher).not.toHaveBeenCalled();saved=decodeSavedStepUpload(JSON.parse(JSON.stringify(value)),scope);expect(Object.keys(value).sort()).toEqual(['documentType','executionVersion','filename','mimeType','planRevision','requestKey','sha256','shipmentId','size','stepId'].sort())});
 expect(saved?.sha256).toMatch(/^[a-f0-9]{64}$/);
 await expect(uploadStepEvidence(scope,'inspection',key,{...file,arrayBuffer:async()=>new Uint8Array([3,2,1]).buffer},value=>{if(!saved||!sameStepUpload(saved,value))throw Error('Evidence recovery file changed')})).rejects.toThrow('Evidence recovery file changed');
 expect(fetcher).toHaveBeenCalledTimes(1);
});
