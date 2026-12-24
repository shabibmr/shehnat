import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/kyc/domain/kyc_data.dart';
import 'package:shehnat_investor/features/kyc/presentation/bloc/kyc_state.dart';
import 'package:shehnat_investor/features/kyc/presentation/verification_stepper.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/registration/legal_documents.dart';

const draft = KycDraft({
  'firstName':'Amina','lastName':'Example','dateOfBirth':'1990-01-01',
  'mobile':'+971501234567','line1':'Address','city':'Dubai',
  'occupation':'Engineer','sourceOfFunds':'Salary','idNumber':'fixture-id',
  'idExpiryDate':'2099-01-01',
},'ae','ae','passport');

KycSnapshot snapshot({String status='draft',int version=1,bool ready=true}) =>
  KycSnapshot([KycApplication(id:'app',applicationType:'identity_kyc',status:status,
    currentRevision:version,version:version)],const [KycCountry('ae','UAE')],
    LegalDocuments([
      LegalDocument(id:'terms-$version',code:'terms_of_service',title:'Terms',body:'Fixture',revision:version,accepted:false),
      LegalDocument(id:'privacy-$version',code:'privacy_notice',title:'Privacy',body:'Fixture',revision:version,accepted:false),
    ],ready),const {});

const evidence = {
  'photo_id':KycEvidence('photo_id','photo','id.pdf'),
  'proof_of_address':KycEvidence('proof_of_address','address','proof.pdf'),
};

void main(){
  test('preparation counts only current supported sections, never review or approval',(){
    final result=KycJourney.from(draft,KycState(snapshot:snapshot(),evidence:evidence,
      accepted:const {'terms-1','privacy-1'}));
    expect(result.entered,KycJourney.preparation.toSet());
    expect(result.entered.contains(KycSection.review),isFalse);
    expect(draft.validate(snapshot(),DateTime(2026,12,16)),isNull);
  });
  test('legal changes, missing publication, duplicate scans and stale outcomes cannot show ready',(){
    final revised=KycJourney.from(draft,KycState(snapshot:snapshot(version:2),evidence:evidence,
      accepted:const {'terms-1','privacy-1'}));
    expect(revised.entered.contains(KycSection.legal),isFalse);
    final duplicate=KycJourney.from(draft,KycState(snapshot:snapshot(ready:false),
      evidence:const {'photo_id':KycEvidence('photo_id','same','a.pdf'),
        'proof_of_address':KycEvidence('proof_of_address','same','b.pdf')},
      accepted:const {'terms-1','privacy-1'}));
    expect(duplicate.entered.contains(KycSection.evidence),isFalse);
    expect(duplicate.entered.contains(KycSection.legal),isFalse);
    for(final state in [
      KycState(snapshot:snapshot(),requiresReload:true,evidence:evidence),
      KycState(snapshot:snapshot(),confirmed:true,evidence:evidence),
      KycState(snapshot:snapshot(status:'rejected'),evidence:evidence),
    ]) {
      expect(KycJourney.from(draft,state).entered,isEmpty);
    }
  });
  test('missing required fields and unselected recovered evidence do not count',(){
    final result=KycJourney.from(const KycDraft({},null,null,null),KycState(snapshot:snapshot()));
    expect(result.entered,isEmpty);
  });
}
