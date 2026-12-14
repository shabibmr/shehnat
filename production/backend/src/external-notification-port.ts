import {renderNotificationTemplate} from './notification-templates.js';
export type ExternalChannel='email'|'push';
export type DeliveryRequest={notificationId:string;channel:ExternalChannel;destinationRef:string;templateCode:string};
export type ProviderResult={status:'accepted';reference:string}|{status:'retryable'|'rejected';code:'provider_unavailable'|'invalid_destination'|'provider_rejected'};
export interface NotificationProvider{
 readonly channel:ExternalChannel;
 /** Implementations must support durable idempotency or reliable outcome lookup before retry. */
 send(request:{idempotencyKey:string;destinationRef:string;title:string;body:string},signal:AbortSignal):Promise<ProviderResult>;
}
const uuid=/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/;
export function validateExternalDeliveryRequest(request:DeliveryRequest){
 if(!request||typeof request.notificationId!=='string'||!uuid.test(request.notificationId)||!['email','push'].includes(request.channel)||typeof request.destinationRef!=='string'||!/^[A-Za-z0-9:_-]{1,200}$/.test(request.destinationRef)||typeof request.templateCode!=='string')throw Error('invalid delivery identity');
 return renderNotificationTemplate(request.templateCode);
}
/** Pure adapter contract. Destination is an opaque trusted reference, not request-supplied address.
 * No queue claim, recipient resolver, configured provider or external activation is supplied.
 */
export async function deliverThroughProvider(request:DeliveryRequest,providers:ReadonlyMap<ExternalChannel,NotificationProvider>,signal:AbortSignal):Promise<ProviderResult>{
 // Capture validated identity once, before consulting the adapter. A mutable
 // caller object must not change destination or idempotency identity afterward.
 const identity={notificationId:request?.notificationId,channel:request?.channel,destinationRef:request?.destinationRef,templateCode:request?.templateCode};
 const copy=validateExternalDeliveryRequest(identity);
 const provider=providers.get(identity.channel);
 if(!provider||provider.channel!==identity.channel)throw Error('provider not configured');
 signal.throwIfAborted();
 let result:ProviderResult;
 try{result=await provider.send({idempotencyKey:'shehnat-notification:'+identity.notificationId,destinationRef:identity.destinationRef,...copy},signal)}catch{throw Error('provider outcome unavailable')}
 // An ambiguous transport outcome must remain unresolved, never a synthetic rejection or success.
 if(!result||typeof result!=='object')throw Error('invalid provider outcome');
 if(result.status==='accepted'){
  if(typeof result.reference!=='string'||!/^[A-Za-z0-9:_.-]{1,200}$/.test(result.reference))throw Error('invalid provider receipt');
 }else if(!['retryable','rejected'].includes(result.status)||!['provider_unavailable','invalid_destination','provider_rejected'].includes(result.code))throw Error('invalid provider outcome');
 return result.status==='accepted'?{status:'accepted',reference:result.reference}:{status:result.status,code:result.code};
}
