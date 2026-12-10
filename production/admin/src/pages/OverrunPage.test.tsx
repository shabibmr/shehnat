import {describe,it,expect,vi} from 'vitest';
import {renderToStaticMarkup} from 'react-dom/server';
import {allowedActions,type OverrunQuote} from '../api/overrun';
import {QuoteAmounts} from './OverrunPage';
vi.mock('../auth/auth',()=>({useMe:vi.fn()}));
const quote:OverrunQuote={listingId:'listing',listingVersionId:'revision',expenseId:'expense',expenseVersion:2,amountCents:'9007199254740993',budgetExcessCents:'1',proceedsCents:'200',shortfallCents:'100',availableCapitalCents:'0',executionEnabled:false};
describe('overrun safeguards',()=>{
 it('renders integer cents without rounding or editable amounts',()=>{const html=renderToStaticMarkup(<QuoteAmounts quote={quote}/>);expect(html).toContain('USD 90,071,992,547,409.93');expect(html).toContain('USD 1.00');expect(html).not.toContain('<input')});
 it('blocks approval and execution with closed gates',()=>{expect(allowedActions('proposed',false,true)).toEqual(['reject','cancel']);expect(allowedActions('approved',false,true)).toEqual(['cancel'])});
 it('requires finance permission and valid lifecycle',()=>{expect(allowedActions('proposed',true,false)).toEqual([]);expect(allowedActions('executed',true,true)).toEqual([]);expect(allowedActions('approved',true,true)).toEqual(['execute','cancel'])});
});
