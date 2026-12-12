import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/listings/domain/listings.dart';
const id='11111111-1111-1111-1111-111111111111',other='22222222-2222-2222-2222-222222222222';
OwnedListing row(String id,String status)=>OwnedListing.fromJson({'id':id,'listing_number':id,'status':status,'version':1});
void main(){
  test('uncertain draft recovery shows candidates without claiming ownership of command',(){
    final before=ListingsSnapshot([row(id,'draft')],loadedAt:DateTime.utc(2026));
    final after=ListingsSnapshot([row(id,'draft'),row(other,'draft')],loadedAt:DateTime.utc(2026));
    expect(draftCandidates(before,after).single.id,other);
  });
  test('detail hydrates title and financial value from plan',(){
    final d=ListingDetail.fromJson({'listing':{'id':id,'listing_number':'L-1','status':'draft','version':2},
      'plan':{'name':'Synthetic product','funding_target_cents':'100000'},'shipments':[{'id':other,'name':'Shipment'}]});
    expect(d.listing.title,'Synthetic product');expect(d.listing.targetCents,'100000');expect(d.shipments.length,1);
  });
}
