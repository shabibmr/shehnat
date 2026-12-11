import type {DeliveryRequest,ExternalChannel,NotificationProvider,ProviderResult} from './external-notification-port.js';
import {deliverThroughProvider} from './external-notification-port.js';
export type LookupResult={status:'accepted';reference:string}|{status:'definitely_not_accepted'}|{status:'unknown'};
export interface RecoverableNotificationProvider extends NotificationProvider {
 /** Authoritative outcome lookup for this exact durable idempotency key. Absence is not proof unless provider guarantees it. */
 lookup(idempotencyKey:string,signal:AbortSignal):Promise<LookupResult>;
}
export type RecoveryOutcome={status:'blocked';reason:'consent_required'|'destination_changed'|'provider_not_configured'}|{status:'unknown';reason:'lookup_uncertain'|'send_uncertain'}|ProviderResult;
/** Existing explicit consent and destination identity must come from trusted storage.
 * This is a provider boundary, not a queue, consent store or real delivery activation.
 * On recovery never send again unless an authoritative lookup proves non-acceptance.
 */
export async function recoverExternalDelivery(request:DeliveryRequest,authorization:{consentVerified:boolean;currentDestinationRef:string|null},providers:ReadonlyMap<ExternalChannel,RecoverableNotificationProvider>,signal:AbortSignal):Promise<RecoveryOutcome>{
 if(authorization.consentVerified!==true)return {status:'blocked',reason:'consent_required'};
 if(authorization.currentDestinationRef!==request.destinationRef)return {status:'blocked',reason:'destination_changed'};
 if(!/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/.test(request.notificationId))throw Error('invalid notification identity');
 const provider=providers.get(request.channel);
 if(!provider||provider.channel!==request.channel)return {status:'blocked',reason:'provider_not_configured'};
 signal.throwIfAborted();
 let found:LookupResult;
 try{found=await provider.lookup('shehnat-notification:'+request.notificationId,signal)}catch{return {status:'unknown',reason:'lookup_uncertain'}}
 if(found?.status==='accepted'&&typeof found.reference==='string'&&/^[A-Za-z0-9:_.-]{1,200}$/.test(found.reference))return found;
 if(found?.status!=='definitely_not_accepted'||signal.aborted)return {status:'unknown',reason:'lookup_uncertain'};
 try{return await deliverThroughProvider(request,providers,signal)}catch{return {status:'unknown',reason:'send_uncertain'}}
}
