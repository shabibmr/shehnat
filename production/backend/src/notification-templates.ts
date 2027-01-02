// Fixed historical-event copy. Never interpolate payment details, reasons, names or evidence.
const templates={
 'kyc.submitted':'Identity verification submitted','kyc.approved':'Identity verification approved','kyc.rejected':'Identity verification rejected','kyc.returned':'Identity verification returned for review',
 'manager.submitted':'Deal Broker registration submitted','manager.approved':'Deal Broker registration approved','manager.rejected':'Deal Broker registration rejected','manager.returned':'Deal Broker registration returned for review',
 'registration.reopened':'Registration reopened','listing.approved':'Listing approved','listing.review_closed':'Listing review closed','listing.funded':'Contribution recorded','listing.withdrawn':'Listing withdrawn',
 'overrun.approve':'Expense overrun approved','overrun.reject':'Expense overrun rejected','overrun.cancel':'Expense overrun cancelled','overrun.execute':'Expense overrun execution recorded',
 'proceeds.approve':'Proceeds utilization approved','proceeds.reject':'Proceeds utilization rejected','proceeds.cancel':'Proceeds utilization cancelled','proceeds.consumed':'Proceeds utilization recorded',
 'shipment.activate':'Shipment activated','shipment.start':'Shipment step started','shipment.complete':'Shipment step completed','shipment.verify':'Shipment step verified',
 'expense.proposed':'Expense proposed','expense.approved':'Expense approved','expense.rejected':'Expense rejected','expense.closed':'Expense closed',
 'withdrawal.pending':'Withdrawal requested','withdrawal.review':'Withdrawal review recorded','withdrawal.approved':'Withdrawal approved','withdrawal.rejected':'Withdrawal rejected','contribution.refunded':'Contribution refund recorded'
} as const;
export function renderNotificationTemplate(code:string){
 if(!Object.hasOwn(templates,code))throw Error('unsupported notification template');
 return {title:'SHEHNAT',body:templates[code as keyof typeof templates]+'. Open the app for current details.'};
}
export const notificationTemplateCodes=Object.freeze(Object.keys(templates));

/** In-app only additions. Do not extend the external-provider allowlist implicitly. */
const inAppOnly={
 'listing.staff_funded':'Our staff added an investment for you',
 'kyc.renewal_due':'Your ID expires soon. Renew it to keep investing',
 'shipment.amendment_applied':'Shipment plan amendment applied',
 'shipment.delay_reported':'Shipment delay reported',
 'shipment.delay_resolved':'Shipment delay resolved',
 'application.comment':'Application review comment available'
} as const;
export function renderInAppNotificationTemplate(code:string){
 if(Object.hasOwn(inAppOnly,code))return {title:'SHEHNAT',body:inAppOnly[code as keyof typeof inAppOnly]+'. Open the app for current details.'};
 return renderNotificationTemplate(code);
}
export const inAppNotificationTemplateCodes=Object.freeze([...notificationTemplateCodes,...Object.keys(inAppOnly)]);
