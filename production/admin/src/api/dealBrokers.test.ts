import {describe,it,expect} from 'vitest';
import {decodeBrokers,decodeExposureHistory,decodeProfile,decodeDocuments,decodeBankAccounts,sameProfileSnapshot,type BrokerProfile} from './dealBrokers';
const id='01900000-0000-7000-8000-000000000001';
describe('Deal Broker exact monetary responses',()=>{
 it('preserves exact amounts and independent versions',()=>{
 const row={party_id:id,trading_name:null,exposure_limit_cents:'999999999999999999',profile_version:2,role_version:1,role_status:'active',
  party_number:'P-1',display_name:'Synthetic',email:'broker@example.invalid',registration_country_id:null,kyc_status:'approved',exposure_used_cents:'0',live_listing_count:0,approved_at:null};
 expect(decodeBrokers({items:[row],hasMore:false,nextCursor:null}).items[0]).toMatchObject({limit:'999999999999999999',profileVersion:2,roleVersion:1});
 expect(()=>decodeBrokers({items:[{...row,exposure_limit_cents:100}],hasMore:false,nextCursor:null})).toThrow();
 });
 it('rejects a missing cursor and preserves nullable previous amount',()=>{
 const row={id,actor_id:id,created_at:'2026-12-11T12:00:00Z',previous_cents:null,new_cents:'1',profile_version:2,reason:'test',kind:'amendment',exposure_source:null};
 expect(decodeExposureHistory({items:[row],hasMore:false,nextCursor:null}).items[0]?.previous).toBeNull();
 expect(()=>decodeExposureHistory({items:[row],hasMore:true,nextCursor:null})).toThrow();
 });
});

it('preserves exact historical approval and unknown original fields',()=>{
 const row={id,actor_id:id,created_at:'2026-12-11T12:00:00Z',previous_cents:null,new_cents:'999999999999999999',profile_version:null,reason:null,kind:'initial_approval',exposure_source:null};
 expect(decodeExposureHistory({items:[row],hasMore:false,nextCursor:null}).items[0]).toMatchObject({kind:'initial_approval',next:'999999999999999999',profileVersion:null,reason:null,source:null});
 expect(()=>decodeExposureHistory({items:[{...row,profile_version:1}],hasMore:false,nextCursor:null})).toThrow();
});

const profile:BrokerProfile={partyId:id,profileVersion:2,roleVersion:1,roleStatus:'active',kycStatus:'approved',
 party:{partyNumber:'P-1',displayName:'Synthetic',email:'broker@example.invalid',userStatus:'active',nationalityId:null,residenceCountryId:null,kycVerifiedAt:null,createdAt:'2026-12-01T00:00:00Z',idExpiryDate:null,idExpired:false,idBlocksListings:false},
 trading:{name:null,registrationCountryId:null,registrationNumber:null,activities:null,yearsOfExperience:null,previousShipmentCount:null,approvedAt:null},
 exposure:{limitCents:'999999999999999998',usedCents:'0',availableCents:'999999999999999998'},listingCounts:{live:1},restrictions:[],
 actions:{canSuspend:false,suspendBlockers:['open_listings'],canReactivate:false,reactivateBlockers:[]}};

it('accepts only a complete broker profile with exact string amounts',()=>{
 expect(decodeProfile(profile)).toEqual(profile);
 for(const broken of [{exposure:{...profile.exposure,limitCents:100}},{party:{...profile.party,email:null}},{listingCounts:{live:'1'}},{actions:{...profile.actions,canSuspend:'yes'}},{restrictions:[{}]}])
  expect(()=>decodeProfile({...profile,...broken})).toThrow();
});

it('requires the exact reviewed profile before issuing a versioned change',()=>{
 expect(sameProfileSnapshot(profile,{...profile})).toBe(true);
 for(const changed of [{profileVersion:3},{roleVersion:2},{roleStatus:'suspended'},{exposure:{...profile.exposure,limitCents:'999999999999999999'}},{partyId:'another'}])
  expect(sameProfileSnapshot(profile,{...profile,...changed})).toBe(false);
 expect(sameProfileSnapshot(profile,undefined)).toBe(false);
});

it('pages tab rows by their own identifier and rejects a partial row',()=>{
 const file={versionId:id,documentType:'trade_licence',purpose:'trading_evidence',applicationNumber:'APP-1',revision:1,fileName:'licence.pdf',mimeType:'application/pdf',sizeBytes:'10',scanStatus:'clean',uploadedBy:'applicant',uploadedAt:'2026-12-11T00:00:00Z'};
 expect(decodeDocuments({items:[file],hasMore:true,nextCursor:id}).items).toEqual([file]);
 expect(()=>decodeDocuments({items:[file],hasMore:true,nextCursor:'01900000-0000-7000-8000-000000000002'})).toThrow();
 expect(()=>decodeBankAccounts({items:[{id}],hasMore:false,nextCursor:null})).toThrow();
});
