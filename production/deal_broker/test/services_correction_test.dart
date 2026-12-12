import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/services/domain/services.dart';
const id='11111111-1111-1111-1111-111111111111';
void main(){
 test('exposure stays in integer cents',(){expect(exposureCents('123456789012345678'),BigInt.parse('123456789012345678'));expect(()=>exposureCents(1.5),throwsFormatException);});
 test('past and upcoming deadlines remain distinct',(){
   final now=DateTime.utc(2026,12,12),past=BrokerActivity(kind:ActivityKind.depositDeadline,listingId:id,label:'Check',due:now.subtract(const Duration(days:1))),future=BrokerActivity(kind:ActivityKind.reviewOffer,listingId:id,label:'Review',due:now.add(const Duration(days:1))),undated=BrokerActivity(kind:ActivityKind.startStep,listingId:id,label:'Step');
   expect(sortedActivities([future,undated,past],now:now),[past,future,undated]);
   expect(sortedActivities([future,undated,past],now:now,filter:'overdue'),[past]);
 });
 test('reject timestamps without offset',()=>expect(()=>serviceDate('2026-12-12T12:00:00'),throwsFormatException));
 test('document filtering uses actual metadata',(){
   final a=OwnedDocument.fromJson({'id':id,'document_type':'photo_id','status':'active','created_at':'2026-12-12T00:00:00Z'});
   expect(DocumentIndex([a]).filter('',status:'active',query:'photo'),[a]);
   expect(()=>DocumentIndex([a,a]),throwsStateError);
 });
}
