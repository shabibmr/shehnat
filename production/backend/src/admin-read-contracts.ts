// These contracts describe the existing read payloads, not new permissions or
// DB commands. Preserve additional fields until each producer is fully audited.
const string = {type:'string'};
const integer = {type:'integer'};
const boolean = {type:'boolean'};
const nullableString = {type:'string',nullable:true};
const array = (items:Record<string,unknown>) => ({type:'array',items});
const object = (properties:Record<string,unknown>, required=Object.keys(properties)) =>
  ({type:'object',properties,required,additionalProperties:true});
const items = (row:Record<string,unknown>) => object({items:array(row)});

// The existing global error handler returns exactly these two fields.
// Only explicit status codes are declared, not a guessed success payload.
export const apiErrorResponse = {
  type:'object',required:['code','requestId'],
  properties:{code:string,requestId:string},additionalProperties:false,
};
const errors = Object.fromEntries([400,401,403,404,409,422,429,500,503]
  .map(status=>[status,apiErrorResponse]));
const read = (success:Record<string,unknown>) => ({200:success,...errors});

export const adminReadResponses = {
  countries:read(items(object({id:string,iso2:string,iso3:string,name:string,phone_code:nullableString}))),
  categories:read(items(object({id:string,code:string,name:string,parent_id:nullableString}))),
  me:read(object({id:string,accountType:string,partyId:nullableString,
    permissions:array(string),canReopenRegistrations:boolean})),
  // Migration 037 staff_approval_queue; app.ts removes requested_at.
  approvals:read(items(object({id:string,subject_type:string,status:string,
    current_step_id:nullableString,assigned_to:nullableString,version:integer}))),
  // Migration 043 staff_rejected_registrations.
  rejectedRegistrations:read(items(object({id:string,application_type:string,
    status:{type:'string',enum:['rejected']},version:integer,current_revision:integer,
    display_name:nullableString,decision_reason:nullableString}))),
  reviewers:read({type:'object',required:['items','hasMore'],properties:{items:array({
    type:'object',required:['id','email'],properties:{id:{type:'string',
      pattern:'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'},email:string}
  }),hasMore:boolean}}),
};

// Effective SQL projections: migrations 021, 025, 041, 044 and 049.
// Pending decisions omit final-only fields; cents must remain exact strings.
const cents={type:'string',pattern:'^[0-9]+$'};
const decision=(extra:Record<string,unknown>)=>object({status:string,version:integer,...extra},['status','version']);
export const adminDomainResponses={
 assignment:read(object({id:string,status:string,assigned_to:nullableString,version:integer})),
 reopen:read(object({applicationId:string,status:{type:'string',enum:['returned']},version:integer,revision:integer})),
 history:read(object({items:array(object({id:string,step_id:string,actor_id:string,action:string,assignee_id:nullableString,reason:nullableString,created_at:string})),hasMore:boolean,status:string,version:integer})),
 kycCheck:read(object({checkId:string,version:integer})),
 kycDecision:read(decision({investorActivated:boolean})),
 managerExposure:read(object({defaultExposureLimitCents:cents,version:integer})),
 managerDecision:read(decision({managerActivated:boolean,exposureLimitCents:{...cents,nullable:true}})),
};

// Effective master data and shareholder SQL projections (001,002,045,053,059).
const paged=(row:Record<string,unknown>)=>object({items:array(row),hasMore:boolean});
const categoryFields={id:string,code:string,name:string,description:nullableString,
 parent_id:nullableString,sort_order:integer,is_active:boolean,version:integer};
const restrictionFields={id:string,country_id:string,restriction_type:string,reason:string,
 effective_from:string,effective_to:nullableString,created_by:nullableString,revoked_at:nullableString,
 revoked_by:nullableString,created_at:string,version:integer};
const goodsFields={id:string,name:string,reason:string,is_active:boolean,version:integer,
 created_at:string,updated_at:string};
// Four table projections share id/version; other fields remain kind-specific.
const masterRow=object({...categoryFields,...restrictionFields,...goodsFields},['id','version']);
export const adminMasterResponses={
 masterList:read(paged(masterRow)),
 categorySave:read(object(categoryFields)),
 countryBlock:read(object(restrictionFields)),
 goodsSave:read(object(goodsFields)),
 shareholders:read(paged(object({party_id:string,display_name:nullableString,status:string,
  version:integer,approved_at:nullableString,reason:nullableString}))),
 shareholderSave:read(object({partyId:string,status:string,version:integer})),
 waiverAssessment:read(object({listingId:string,listingVersionId:string,listingStatus:string,
  buyerPartyId:string,eligibleShareholderBuyer:boolean,draftEligible:boolean,managerDepositPct:string,
  executionEnabled:boolean,approvalRequired:boolean,financialRulesAndShariaReviewRequired:boolean})),
};

// Review projections: 037, 044, 059, 062 and 063. Historical encrypted
// snapshots are extensible objects, not the current submission schema.
const snapshot=object({});
const documentFields={id:string,document_type:string,mime_type:string};
const nullableInteger={type:'integer',nullable:true};
export const adminReviewResponses={
 candidates:read(paged(object({id:string,display_name:nullableString,shareholder_status:string,version:integer,eligible:boolean}))),
 shareholderSave:adminMasterResponses.shareholderSave,
 review:read(object({managerShareholder:boolean,shareholderListing:boolean,buyerPartyId:nullableString,buyerName:nullableString,
  buyerEligible:boolean,waiverRequested:boolean,version:integer,canSelectBuyer:boolean,canAuthorizeWaiver:boolean,
  candidates:array(object({id:string,display_name:nullableString})),hasMore:boolean,financialExecutionEnabled:boolean,
  financialRulesReady:boolean,standInBps:nullableInteger,standInCents:{...cents,nullable:true},independentApprover:boolean})),
 reviewSave:read(object({buyerPartyId:nullableString,waiverRequested:boolean,version:integer,financialExecutionEnabled:boolean})),
 kycDetail:read(object({applicationId:string,revision:integer,version:integer,displayName:nullableString,
  submission:snapshot,documents:array(object({...documentFields,size_bytes:cents})),
  checks:array(object({id:string,notes:nullableString,created_at:nullableString,check_type:string,result:nullableString,status:string,reviewed_by:nullableString,reviewed_at:nullableString,expires_at:nullableString},['check_type','result','status','reviewed_by','reviewed_at','expires_at']))})),
 managerDetail:read(object({applicationId:string,version:integer,profile:snapshot,documents:array(object(documentFields)),
  defaultExposureLimitCents:{...cents,nullable:true},exposureSettingVersion:nullableInteger,canOverrideExposureLimit:boolean})),
};

// Listing review projections: 022/034/035/052/063. SQL JSON numeric
// percentages in terms offers are numbers; bigint cents are explicitly text.
const shareholderFlags=object({shareholderListing:boolean,managerShareholder:boolean,waiverRequested:boolean,financialExecutionEnabled:boolean});
const binarySchema={type:'string',format:'binary'};
const binaryResponse={200:{content:{
 'application/pdf':{schema:binarySchema},
 'image/jpeg':{schema:binarySchema},
 'image/png':{schema:binarySchema},
}},...errors};
export const adminListingResponses={
 queue:read(items(object({id:string,listing_number:string,status:string,version:integer,name:string,
  funding_target_cents:cents,expected_sale_cents:cents,cycle_days:integer,shareholder:shareholderFlags}))),
 detail:read(object({id:string,listingId:string,revision:integer,version:integer,
  assessments:array(object({id:string,market_price_cents:{...cents,nullable:true},assessment:nullableString,
   outcome:string,assessed_by:string,created_at:string})),
  documents:array(object({id:string,mime_type:string,size_bytes:cents,purpose:string}))})),
 assessment:read(object({id:string,version:integer})),
 termsOffer:read(object({id:string,approval_request_id:string,listing_version_id:string,proposed_by:string,
  manager_capital_pct:{type:'number'},investor_profit_pct:{type:'number'},minimum_investment_cents:cents,
  reason:string,created_at:string,expires_at:string})),
 decision:read(object({status:string,version:integer,listingStatus:string,listingVersion:integer})),
 binary:binaryResponse,
};

// Treasury and withdrawal projections: 006/015/026/052/055/064.
// Preserve nullable left-join values, historical snapshots and replay receipts.
// Treasury balance is signed text; all original monetary values stay strings.
const signedCents={type:'string',pattern:'^-?[0-9]+$'};
const nullableSignedCents={...signedCents,nullable:true};
const nullableBoolean={type:'boolean',nullable:true};
const statusReceipt=object({id:string,status:string,version:integer});
export const adminTreasuryResponses={
 overdue:read(items(object({id:string,name:string,live_at:string,remaining_cents:cents}))),
 propose:{201:object({id:string,approvalRequestId:string,status:{type:'string',enum:['proposed']}}),...errors},
 requests:read(items(object({id:string,listing_id:string,listing_version_id:string,
  request_type:string,amount_cents:cents,reason:string,requested_by:string,status:string,
  approval_request_id:nullableString,created_at:string,overrun_request_id:nullableString,
  approval_version:nullableInteger,current_step_id:nullableString,assigned_to:nullableString}))),
 review:read(object({status:string,version:integer,assigned_to:nullableString})),
 execute:read(object({contributionId:string,journalId:string,replayed:boolean})),
 detail:read(object({id:string,listingId:string,status:string,approvalStatus:nullableString,
  version:nullableInteger,amountCents:cents,remainingCents:{...cents,nullable:true},
  treasuryBalanceCents:nullableSignedCents,amountStillMatches:nullableBoolean,
  hasSufficientBalance:boolean,executionEnabled:boolean,contributionId:nullableString,journalId:nullableString,
  history:array(object({id:string,actor_id:string,action:string,assignee_id:nullableString,reason:nullableString,created_at:string})),
  hasMore:boolean,canCancel:boolean})),
 cancel:read(statusReceipt),
 withdrawalList:read(object({items:array(object({id:string,party_id:string,amount_cents:cents,status:string,
  version:integer,bank_name_snapshot:nullableString,bank_last_four_snapshot:nullableString,created_at:string,
  finance_approved_by:nullableString,owner_approved_by:nullableString,hold_status:string})),hasMore:boolean,externalPayoutEnabled:boolean})),
 withdrawalDecision:read(statusReceipt),
 expenseDecision:read(object({id:string,status:string,version:integer,journalId:nullableString,replayed:boolean})),
};

// ADM-010: effective producers in migrations 060, 061, 064, 067, 068.
// Keep optional variant fields optional; additional historical fields are
// passed through rather than projected away by response serialization.
const nullable=(schema:Record<string,unknown>)=>({...schema,nullable:true});
const created=(schema:Record<string,unknown>)=>({201:schema,...errors});
const createdOrReplay=(schema:Record<string,unknown>)=>({200:schema,201:schema,...errors});
const overrunReceiptFields={id:string,status:string,version:integer,shortfallCents:cents,replayed:boolean,
 contributionId:nullableString,journalId:nullableString};
const overrunReceipt=object(overrunReceiptFields,['id','status','version','shortfallCents','replayed']);
const abandonReceipt=object({id:string,status:string,version:integer,reason:string,replayed:boolean});
const overrunOutcome=nullable(object({...overrunReceiptFields,reason:string},['id','status','version','replayed']));
const salesOutcomeFields={id:string,status:string,version:integer,amountCents:cents,replayed:boolean,
 receiptId:nullableString,journalId:nullableString,exceptionType:string,reason:string};
const salesOutcome=object(salesOutcomeFields,['id','status']);
const shortfallReceipt=object({id:string,status:string,amountCents:cents,replayed:boolean},['id','status','amountCents']);
const invoiceReceipt=object({id:string,status:string,version:integer,replayed:boolean},['id','status','version']);
const receiptDecision=object({id:string,status:string,version:integer,receiptId:nullableString,journalId:nullableString,exceptionType:string,replayed:boolean},['id','status','version','replayed']);
const overrunItem=object({id:string,expense_id:string,shipment_id:string,can_decide:boolean,version:integer,status:string,
 amount_cents:cents,budget_excess_cents:cents,proceeds_cents:cents,shortfall_cents:cents,reason:string,
 evidence_version_id:string,created_at:string,decision_reason:nullableString,contribution_id:nullableString,journal_id:nullableString});
const journalRow=(outcome:Record<string,unknown>,kinds:string[])=>object({id:string,kind:{type:'string',enum:kinds},
 target_id:string,payload:snapshot,created_at:string,outcome,completed_at:nullableString,version:integer});
const salesKinds=['invoice','invoice_confirm','invoice_return','invoice_resubmit','receipt','receipt_correct','receipt_decision','shortfall','shortfall_decision','reservation','reservation_decision'];
const collection=object({expectedSaleCents:cents,invoiceAmountCents:cents,receivedCents:cents,approvedShortfallCents:cents,
 outstandingCents:cents,collectionStatus:string,collectionClosed:boolean},['collectionStatus','collectionClosed']);
const sale=object({id:string,status:string,version:integer,invoiceReference:string,invoiceDate:string,
 evidenceVersionId:string,decisionReason:nullableString,expectedSaleCents:cents,confirmedAt:nullableString,
 invoiceAmountCents:cents,receivedCents:cents,approvedShortfallCents:cents,outstandingCents:cents,collectionStatus:string});
const shipmentCollection=object({shipmentId:string,operationalStage:integer,collection});
const reconciliationFields={listingId:string,capitalCents:cents,refundCents:cents,receivedCents:cents,paidExpenseCents:cents,
 expectedEscrowCents:signedCents,actualEscrowCents:nullableSignedCents,reconciliationStatus:string,
 preconditionsSatisfied:boolean,blockers:array(string),settlementAuthorized:{type:'boolean',enum:[false]}};
const accounts=read(items(object({accountRef:string})));
export const adminOverrunResponses={
 capabilities:read(object({operations:boolean,finance:boolean})),
 discovery:read(paged(object({listing_id:string,listing_name:string,listing_number:string,shipment_id:string,shipment_name:string}))),
 quote:read(object({listingId:string,listingVersionId:string,expenseId:string,expenseVersion:integer,amountCents:cents,
  budgetExcessCents:cents,proceedsCents:cents,shortfallCents:cents,availableCapitalCents:signedCents,quoteDigest:string,
  shipmentId:string,canPropose:boolean,executionEnabled:boolean})),
 summary:read(object({listingId:string,originalTargetCents:cents,initialCapitalCents:cents,overrunCapitalCents:signedCents,
  totalNetCapitalCents:signedCents,reconciliationStatus:string,expectedEscrowCents:signedCents,actualEscrowCents:nullableSignedCents,
  items:array(overrunItem),hasMore:boolean,executionEnabled:boolean})),
 propose:createdOrReplay(overrunReceipt),decide:read(overrunReceipt),run:read(overrunReceipt),
 prepare:read(object({id:string,outcome:overrunOutcome})),
 commands:read(paged(journalRow(overrunOutcome,['proposal','decision']))),
 abandon:read(abandonReceipt),
};
export const adminSalesResponses={
 shipment:read(object({shipmentId:string,operationalStage:nullableInteger,collection,sale:nullable(sale),executionEnabled:boolean})),
 upload:created(object({documentVersionId:string,scanStatus:string})),
 binary:binaryResponse,
 confirm:read(invoiceReceipt),returnInvoice:read(invoiceReceipt),
 receipts:read(paged(object({id:string,status:string,version:integer,amount_cents:cents,received_at:string,created_at:string,
  posted_receipt_id:nullableString,external_reference:nullableString,evidence_version_id:nullableString,
  receiving_account_ref:nullableString,payer_name:nullableString,decision_reason:nullableString,decided_at:nullableString}))),
 receiptDecision:read(receiptDecision),
 shortfallPropose:created(shortfallReceipt),shortfallDecision:read(shortfallReceipt),
 shortfalls:read(paged(object({id:string,status:string,amount_cents:cents,receipt_snapshot_cents:cents,sale_version:integer,
  created_at:string,decided_at:nullableString,reason:nullableString,evidence_version_id:nullableString}))),
 accounts,
 listingSummary:read(object({...reconciliationFields,shipments:array(shipmentCollection)})),
 shipmentSummary:read(object({...reconciliationFields,shipment:nullable(shipmentCollection),
  paidShipmentExpenseCents:nullableSignedCents,receivedShipmentSaleCents:nullableSignedCents})),
 exceptions:read(paged(object({request_id:string,observed_amount_cents:cents,remaining_cents:cents,excess_cents:cents,
  detected_at:string,detection_phase:string,independently_verified:boolean,request_status:string,
  external_reference:string,receiving_account_ref:string,evidence_version_id:string,decision_reason:nullableString,reconciliation_status:string}))),
 access:read(object({allowed:boolean})),
 commands:read(paged(journalRow(nullable(salesOutcome),salesKinds))),
 prepare:read(object({id:string,outcome:nullable(salesOutcome)})),
 run:read(salesOutcome),abandon:read(abandonReceipt),
 context:read(object({shipmentId:string,documentVersionId:string})),
};

// ADM-010: listing detail is a scoped read of the original pg row projections
// (005, 038, 063). Numeric and bigint columns from pg remain exact strings.
// Additional historical columns and terms snapshots must survive serialization.
const listingPlan=object({id:string,listing_id:string,revision:integer,name:string,category_id:string,
 origin_country_id:string,destination_country_id:string,manager_capital_pct:string,investor_profit_pct:string,
 minimum_investment_cents:cents,funding_target_cents:cents,expected_sale_cents:cents,cycle_days:integer,
 product_certificate:nullableString,financial_rule_version_id:string,terms_snapshot:snapshot,created_by:string,created_at:string});
const listingStep=object({id:string,sequence_no:integer,name:string,owner_kind:string,planned_duration_days:integer,
 planned_cost_cents:cents,stage_no:nullableInteger,verification_required:boolean,status:string,
 requirements:array(object({document_type:string,required:boolean}))});
const listingShipment=object({id:string,shipment_number:integer,name:string,planned_start_days:integer,
 expected_goods_cost_cents:cents,expected_sale_cents:cents,container_description:nullableString,
 items:array(object({id:string,description:string,quantity:string,unit:string})),steps:array(listingStep)});
const approvedDisclosure=object({listing_version_id:string,shareholder_listing:boolean,deposit_waived:boolean,
 manager_shareholder:boolean,stand_in_bps:nullableInteger,stand_in_cents:nullableSignedCents,
 shareholder_share_bps:integer,reserve_share_bps:integer,stand_in_funded:boolean,stand_in_refunded:boolean});
const listingDetail=object({
 listing:object({id:string,listing_number:string,status:string,current_revision:integer,created_at:string}),
 plan:nullable(listingPlan),shipments:array(listingShipment),
 parties:array(object({role_code:string,counterparty_name:nullableString,country_id:nullableString})),
 evidence:array(object({document_version_id:string,purpose:string})),
 totals:object({calculated_target_cents:cents,calculated_sale_cents:cents,calculated_cycle_days:string}),
 shareholder:shareholderFlags,approvedShareholder:nullable(approvedDisclosure),
},['listing','plan']);
const cancellationReceipt=object({id:string,status:string,version:integer,replayed:boolean});
const reservation=object({id:string,receipt_id:string,target_expense_id:string,amount_cents:cents,status:string,
 version:integer,reason:string,decision_reason:nullableString,evidence_version_id:string,expense_payment_id:nullableString,
 created_at:string,approved_at:nullableString,consumed_at:nullableString});
const sourceReceipt=object({id:string,shipment_id:string,amount_cents:cents,reserved_cents:cents,
 consumed_cents:cents,available_cents:signedCents});
export const adminRemainingResponses={
 listingDetail:read(listingDetail),
 cancellation:createdOrReplay(cancellationReceipt),
 fundingReconciliation:read(object({listingId:string,status:string,contributionCount:integer,netContributedCents:signedCents,
  escrowBalanceCents:nullableSignedCents,unmatchedContributionCount:integer,fundingOnlyBalanceMatches:nullableBoolean})),
 // system_settings.value is JSONB with a kind check (001). Preserve scalar,
 // array and object settings without coercing to a single type.
 settings:read(items(object({key:string,value:{},value_type:{type:'string',enum:['string','number','boolean','object','array']},
  category:string,is_editable:boolean,version:integer}))),
 proceeds:read(object({listingId:string,receivedCents:cents,reservedCents:cents,consumedCents:cents,
  availableCents:signedCents,expectedEscrowCents:signedCents,actualEscrowCents:nullableSignedCents,
  capitalCommittedCents:cents,reconciliationStatus:string,items:array(reservation),hasMore:boolean,
  receipts:array(sourceReceipt),receiptsHasMore:boolean,executionEnabled:boolean})),
 expenses:read(object({items:array(object({id:string,expense_kind:string,description:string,status:string,
  version:integer,planned_amount_cents:nullableSignedCents,actual_amount_cents:nullableSignedCents,paid_cents:nullableSignedCents,
  ledger_transaction_id:nullableString,created_at:string})),hasMore:boolean,executionEnabled:boolean,paidCents:nullableSignedCents})),
};

// Migration 065: original decisions and replay receipts have distinct optional
// fields. SQL nulls are retained for decisions that do not apply an amendment.
const amendmentReceiptFields={id:string,status:string,version:integer,replayed:boolean};
const amendmentRequired=Object.keys(amendmentReceiptFields);
const amendmentProposalReceipt=object({...amendmentReceiptFields,financeRequired:boolean},amendmentRequired);
const amendmentDecisionReceipt=object({...amendmentReceiptFields,planRevision:nullableInteger,effectiveCycleDays:nullableInteger},amendmentRequired);
const incidentDecisionReceipt=object({...amendmentReceiptFields,financialExecutionAuthorized:{type:'boolean',enum:[false]}},amendmentRequired);
// Migration 065 amendment_read and its effective schedule/snapshot producers.
const amendmentPlan=object({steps:array(object({id:string,sequenceNo:integer,ownerKind:string,ownerUserId:nullableString,
 name:string,verificationRequired:boolean,requiredDocuments:array(string),durationDays:integer,stageId:nullableString,costCents:cents}))});
const amendmentSchedule=object({originalCycleDays:integer,effectiveCycleDays:integer,fundedAt:nullableString,
 revisedExpectedAt:nullableString,late:boolean});
const amendmentStepSchedule=object({stepId:string,plannedEndAt:nullableString,startedAt:nullableString,expectedEndAt:nullableString,late:boolean});
const amendmentHistoryRow=object({id:string,reason:string,before_snapshot:amendmentPlan,after_snapshot:amendmentPlan,
 changes_cost:boolean,created_at:string,kind:string,status:string,version:integer,base_revision:integer,
 applied_revision:nullableInteger,evidence_version_id:string,reviewer_id:nullableString,finance_id:nullableString,decision_reason:nullableString});
const incidentHistoryRow=object({id:string,incident_kind:string,proposed_outcome:nullableString,reason:string,
 evidence_version_id:string,status:string,version:integer,created_at:string,decision_reason:nullableString});
export const adminAmendmentResponses={
 history:read(object({shipmentId:string,planRevision:integer,effectiveCycleDays:integer,schedule:nullable(amendmentSchedule),
  operationsTakeover:boolean,stepSchedule:array(amendmentStepSchedule),effectivePlan:amendmentPlan,
  items:array(amendmentHistoryRow),hasMore:boolean,incidents:array(incidentHistoryRow),incidentsHasMore:boolean,executionEnabled:boolean})),
 propose:createdOrReplay(amendmentProposalReceipt),
 decide:read(amendmentDecisionReceipt),
 report:createdOrReplay(object(amendmentReceiptFields)),
 incidentDecision:read(incidentDecisionReceipt),
 zeroWriteoff:read(object({...amendmentReceiptFields,resolutionId:string,receivedCents:{type:'string',enum:['0']}})),
};
