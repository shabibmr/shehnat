import {describe,it,expect} from 'vitest';
import {treasuryActions} from './treasuryPolicy';
import type {TreasuryDetail,TreasuryRequest} from '../api/treasury';
const row:TreasuryRequest={id:'r',listing_id:'l',listing_version_id:'v',request_type:'overdue_fill',amount_cents:'1000',reason:'reason',requested_by:'maker',status:'proposed',approval_request_id:'a',created_at:'date',overrun_request_id:null,approval_version:1,current_step_id:'step',assigned_to:null};
const d:TreasuryDetail={id:'r',listingId:'l',status:'proposed',approvalStatus:'pending',version:1,amountCents:'1000',remainingCents:'1000',treasuryBalanceCents:'1000',amountStillMatches:true,hasSufficientBalance:true,executionEnabled:false,contributionId:null,journalId:null,history:[],hasMore:false,canCancel:false};
describe('treasury action guards',()=>{
 it('blocks maker and mismatched versions',()=>{expect(treasuryActions(row,d,'maker')).toEqual([]);expect(treasuryActions(row,{...d,version:2},'reviewer')).toEqual([]);});
 it('requires assignment for review',()=>{expect(treasuryActions(row,d,'reviewer')).toEqual(['assign']);expect(treasuryActions({...row,assigned_to:'reviewer'},d,'reviewer')).toEqual(['unassign','approve','reject','return']);});
 it('requires open execution gates and exact balance conditions',()=>{const approved={...row,status:'approved'},detail={...d,status:'approved',approvalStatus:'approved'};expect(treasuryActions(approved,detail,'reviewer')).toEqual([]);expect(treasuryActions(approved,{...detail,executionEnabled:true},'reviewer')).toEqual(['execute']);expect(treasuryActions(approved,{...detail,executionEnabled:true,amountStillMatches:false},'reviewer')).toEqual([]);expect(treasuryActions(approved,{...detail,executionEnabled:true,journalId:'posted'},'reviewer')).toEqual([]);});
});
