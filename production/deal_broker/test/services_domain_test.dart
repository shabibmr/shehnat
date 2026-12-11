import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/services/domain/services.dart';
const id='11111111-1111-1111-1111-111111111111';
const other='22222222-2222-2222-2222-222222222222';
void main(){
  test('activities honor assignment, activation and funding',(){
    final execution={'shipmentId':id,'version':1,'steps':[{'id':other,'shipment_id':id,'name':'Synthetic',
      'sequence_no':1,'status':'pending','owner_kind':'manager','owner_user_id':id,'verification_required':false}]};
    expect(stepActivities(id,id,execution,live:true,fullyFunded:true).single.kind,ActivityKind.startStep);
    expect(stepActivities(id,other,execution,live:true,fullyFunded:true),isEmpty);
    expect(stepActivities(id,id,execution,live:true,fullyFunded:false),isEmpty);
  });
  test('signed cash result remains exact',(){
    expect(serviceMoney(BigInt.parse('-123456789012345678')),'-1234567890123456.78');
    expect(()=>serviceCents('1.5'),throwsFormatException);
  });
  test('document metadata filtered by actual type',(){
    final doc=OwnedDocument.fromJson({'id':id,'document_type':'photo_id','status':'active','created_at':'2026-12-11T00:00:00Z'});
    final index=DocumentIndex([doc]);
    expect(index.filter('photo_id'),[doc]);expect(index.filter('sale_invoice'),isEmpty);
  });
}
