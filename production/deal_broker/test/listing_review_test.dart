import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/approvals/domain/listing_review.dart';
const id='11111111-1111-1111-1111-111111111111';
ListingLifecycle lifecycle(String status,int version)=>ListingLifecycle.fromJson({
  'id':id,'status':status,'version':version,'revision':2,'depositDeadline':null,'hasMore':false,'items':[],
});
RevisedOffer offer({String? decision})=>RevisedOffer.fromJson({
  'id':id,'revision':2,'listing_version':3,'listing_status':'returned',
  'manager_capital_pct':'20.0000','investor_profit_pct':'40.0000','minimum_investment_cents':'100',
  'reason':'Synthetic review','expires_at':'2027-01-01T00:00:00Z','decision':decision,
});
void main(){
  test('only current unresolved unexpired returned offers actionable',(){
    final now=DateTime.utc(2026,12,11);
    expect(offer().actionable(lifecycle('returned',3),now),isTrue);
    expect(offer().actionable(lifecycle('returned',4),now),isFalse);
    expect(offer().actionable(lifecycle('rejected',3),now),isFalse);
    expect(offer().actionable(lifecycle('returned',3),DateTime.utc(2027)),isFalse);
    expect(offer(decision:'accept').actionable(lifecycle('returned',3),now),isFalse);
  });
  test('final rejection and live listing cannot be withdrawn',(){
    expect(lifecycle('rejected',3).mayWithdraw,isFalse);
    expect(lifecycle('live',3).mayWithdraw,isFalse);
  });
  test('wallet shortfall is exact and optional',(){
    expect(lifecycle('returned',3).walletShort,isNull);
    final l=ListingLifecycle.fromJson({'id':id,'status':'returned','version':3,'revision':2,'depositDeadline':null,
      'walletShortCents':'12345','hasMore':false,'items':[]});
    expect(reviewMoney(l.walletShort!),'123.45');
  });
  test('exact money and percentage bounds',(){
    expect(reviewMoney('123456789012345678'),'1234567890123456.78');
    expect(()=>reviewPercent('90.0001',20,90),throwsFormatException);
  });
}
