// Read-only reconciliation. Absence is not proof that a command failed or cannot commit.
export type CommandOutcome<T>={state:'not_observed';receipt:null}|{state:'recorded';receipt:T};
export function decodeCommandOutcome<T>(raw:unknown,bindReceipt:(receipt:unknown)=>T):CommandOutcome<T>{
 if(!raw||typeof raw!=='object'||Array.isArray(raw)||Object.getPrototypeOf(raw)!==Object.prototype)throw Error('Invalid configuration command outcome');
 const r=raw as Record<string,unknown>;
 if(Reflect.ownKeys(r).length!==3||!Object.hasOwn(r,'state')||!Object.hasOwn(r,'receipt')||!Object.hasOwn(r,'publicationAuthority')||r.publicationAuthority!==false)throw Error('Invalid configuration command outcome');
 if(r.state==='not_observed'&&r.receipt===null)return {state:'not_observed',receipt:null};
 if(r.state==='recorded'&&r.receipt!==null&&r.receipt!==undefined)return {state:'recorded',receipt:bindReceipt(r.receipt)};
 throw Error('Invalid configuration command outcome');
}
