import {decodeCommandOutcome} from '../lib/configuration-command-outcome';
import {request} from './client';
import {decodeProposalBaseline,decodeProposalPage,decodeProposalReceipt,type ProposalIntent} from './configuration-proposal-model';
const root='/api/v1/staff/configuration/proposals';
export async function proposalBaseline(){return decodeProposalBaseline(await request<unknown>('GET',root+'/baseline'));}
export async function proposalHistory(after:string|null,limit=50){const q=new URLSearchParams({limit:String(limit)});if(after!==null)q.set('after',after);return decodeProposalPage(await request<unknown>('GET',root+'?'+q),after,limit);}
export async function submitProposal(intent:ProposalIntent){return decodeProposalReceipt(await request<unknown>('POST',root,intent));}

export async function reconcileProposal(intent:ProposalIntent){return decodeCommandOutcome(await request<unknown>('POST',root+'/reconcile',intent),decodeProposalReceipt);}
