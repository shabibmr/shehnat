import type {Pool} from 'pg';
const families=['registration','local','financial','domain','unhandled'] as const;
const counters=['backlog','ready','delayed','leased','exhausted','dead'] as const;
type Family=typeof families[number];
type QueueFamily={family:Family;oldestBacklogAgeMs:string|null}&Record<typeof counters[number],string>;
export type QueueHealth={sampledAt:string;families:QueueFamily[]};
const isCount=(v:unknown):v is string=>typeof v==='string'&&/^(0|[1-9][0-9]{0,18})$/.test(v);
/** Never log event identifiers, arbitrary labels, payloads or database errors. */
export function validateQueueHealth(value:unknown):QueueHealth{
 const fail=()=>{throw Error('invalid queue health sample')};
 if(!value||typeof value!=='object'||!('sampledAt' in value)||typeof value.sampledAt!=='string'||!Number.isFinite(Date.parse(value.sampledAt))||!('families' in value)||!Array.isArray(value.families)||value.families.length!==families.length)return fail();
 const result:QueueFamily[]=[];
 for(const [i,f] of families.entries()){
  const row=value.families[i];
  if(!row||typeof row!=='object'||row.family!==f||!counters.every(k=>isCount(row[k])))return fail();
  const backlog=BigInt(row.backlog);
  if(backlog!==BigInt(row.ready)+BigInt(row.delayed)+BigInt(row.leased)+BigInt(row.exhausted))return fail();
  if(backlog===0n?row.oldestBacklogAgeMs!==null:!isCount(row.oldestBacklogAgeMs))return fail();
  result.push({family:f,backlog:row.backlog,ready:row.ready,delayed:row.delayed,leased:row.leased,exhausted:row.exhausted,dead:row.dead,oldestBacklogAgeMs:row.oldestBacklogAgeMs});
 }
 return {sampledAt:value.sampledAt,families:result};
}
export async function readOutboxQueueHealth(client:Pick<Pool,'query'>){
 const {rows}=await client.query<{result:unknown}>('SELECT public.outbox_queue_health() result');
 if(rows.length!==1)throw Error('invalid queue health sample');
 return validateQueueHealth(rows[0].result);
}
