import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/registration/legal_documents.dart';

Map<String, dynamic> doc(String id, String code, {bool accepted = false}) =>
  {'id':id,'code':code,'title':code,'body':'Synthetic test text','revision':1,'locale':'en','accepted':accepted};

void main() {
  test('both distinct published document types are required', () {
    final terms = doc('terms', 'terms_of_service');
    final privacy = doc('privacy', 'privacy_notice');
    expect(LegalDocuments.fromJson({'ready':true,'items':[terms,privacy]}).ready,isTrue);
    expect(LegalDocuments.fromJson({'ready':true,'items':[terms,terms]}).ready,isFalse);
    expect(LegalDocuments.fromJson({'ready':true,'items':[terms]}).ready,isFalse);
    expect(LegalDocuments.fromJson({'ready':false,'items':[terms,privacy]}).ready,isFalse);
  });
  test('acceptance is server reported and requires both versions', () {
    final terms = doc('terms', 'terms_of_service',accepted:true);
    final privacy = doc('privacy', 'privacy_notice');
    expect(LegalDocuments.fromJson({'ready':true,'items':[terms,privacy]}).accepted,isFalse);
    privacy['accepted']=true;
    expect(LegalDocuments.fromJson({'ready':true,'items':[terms,privacy]}).accepted,isTrue);
  });
}
