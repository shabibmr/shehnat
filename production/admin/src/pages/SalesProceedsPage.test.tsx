import {describe,it,expect} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {ProceedsAmounts} from './SalesProceedsPage';
import {sourceEligible,validCents} from '../api/sales';
describe('proceeds workbench',()=>{
 it('keeps exact cents and shows closed gates',()=>{const html=renderToStaticMarkup(<ProceedsAmounts data={{listingId:'l',receivedCents:'9007199254740993',reservedCents:'1',consumedCents:'0',availableCents:'9007199254740992',expectedEscrowCents:'9007199254740993',actualEscrowCents:'9007199254740993',capitalCommittedCents:'0',reconciliationStatus:'matched',items:[],receipts:[],hasMore:false,receiptsHasMore:false,executionEnabled:false}}/>);expect(html).toContain('USD 90,071,992,547,409.93');expect(html).toContain('Proceeds approval and execution disabled')});
 it('rejects same shipment, excess, fractional and invalid allocations',()=>{const a='00000000-0000-0000-0000-000000000001',b='00000000-0000-0000-0000-000000000002';const r={id:a,shipment_id:a,amount_cents:'100',reserved_cents:'20',consumed_cents:'30',available_cents:'50'};expect(sourceEligible(r,b,'50')).toBe(true);expect(sourceEligible(r,b,'51')).toBe(false);expect(sourceEligible(r,a,'1')).toBe(false);expect(validCents('1.1')).toBe(false);expect(validCents('0')).toBe(false)});
});
