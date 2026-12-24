import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import '../domain/kyc_data.dart';
import 'bloc/kyc_state.dart';

enum KycSection { personal, address, financial, evidence, legal, review }

/// Preparation status only. KycDraft.payload and KycBloc remain the only
/// review/submission boundaries; this model cannot grant verification.
class KycJourney {
  const KycJourney(this.entered);
  final Set<KycSection> entered;

  factory KycJourney.from(KycDraft draft, KycState state) {
    final snapshot=state.snapshot;
    if(snapshot==null||snapshot.application?.canSubmit!=true||state.requiresReload||state.confirmed){
      return const KycJourney({});
    }
    final completed=<KycSection>{};
    bool entered(String key){
      final value=draft.value(key);
      return value.isNotEmpty&&value.length<=KycDraft.limits[key]!;
    }
    bool country(String? id)=>snapshot.countries.any((item)=>item.id==id);
    if(['firstName','lastName','dateOfBirth','mobile'].every(entered)&&country(draft.nationality)){
      completed.add(KycSection.personal);
    }
    if(['line1','city'].every(entered)&&country(draft.residence)){
      completed.add(KycSection.address);
    }
    if(['occupation','sourceOfFunds'].every(entered))completed.add(KycSection.financial);
    final photo=state.evidence['photo_id'],address=state.evidence['proof_of_address'];
    if(['idNumber','idExpiryDate'].every(entered)&&const ['passport','national_id','drivers_licence','residence_permit'].contains(draft.idType)&&
      photo?.type=='photo_id'&&address?.type=='proof_of_address'&&photo!.versionId.isNotEmpty&&
      address!.versionId.isNotEmpty&&photo.versionId!=address.versionId){
      completed.add(KycSection.evidence);
    }
    final revisions=snapshot.legal.items.map((item)=>item.id).toSet();
    if(snapshot.legal.ready&&revisions.length==2&&state.accepted.length==2&&revisions.every(state.accepted.contains)){
      completed.add(KycSection.legal);
    }
    return KycJourney(Set.unmodifiable(completed));
  }

  static List<KycSection> get preparation =>
      KycSection.values.where((s) => s != KycSection.review).toList(growable: false);
}

String kycSectionLabel(InvestorStrings copy, KycSection section) => switch (section) {
  KycSection.personal => copy.kycPersonalSection,
  KycSection.address => copy.kycAddressSection,
  KycSection.financial => copy.kycFinancialSection,
  KycSection.evidence => copy.kycEvidenceSection,
  KycSection.legal => copy.kycLegalSection,
  KycSection.review => copy.kycReviewSection,
};

/// One row per section: its state and one action. The next section to finish
/// is marked. Rows navigate only within the current in-memory form.
class VerificationStepper extends StatelessWidget {
  const VerificationStepper({super.key,required this.journey,required this.onSection});
  final KycJourney journey;
  final ValueChanged<KycSection>? onSection;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    final text = Theme.of(context).textTheme;
    final count=journey.entered.length;
    final total=KycJourney.preparation.length;
    final next=KycJourney.preparation.firstWhere(
      (section)=>!journey.entered.contains(section),orElse:()=>KycSection.review);
    Widget row(KycSection section) {
      final done=journey.entered.contains(section);
      final current=section==next;
      final status=section==KycSection.review
        ?(current?copy.kycStepReady:copy.kycStepWaiting)
        :!done?copy.kycNeedsAttention
        :section==KycSection.evidence?copy.kycEvidenceSelected
        :section==KycSection.legal?copy.kycLegalSelected:copy.kycFieldsEntered;
      final action=done?copy.kycStepEdit
        :current&&section!=KycSection.review?copy.kycStepComplete:copy.kycStepOpen;
      return Padding(padding:const EdgeInsets.only(top:ShehnatSpace.space1),
        child:OutlinedButton(key:ValueKey('kyc-step-${section.name}'),
          onPressed:onSection==null?null:()=>onSection!(section),
          style:OutlinedButton.styleFrom(
            minimumSize:const Size(48,56),
            padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),
            side:BorderSide(color:current?tokens.accentText:tokens.line,width:current?2:1),
            shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(ShehnatRadius.panel))),
          child:Row(children:[
            Icon(done?Icons.check_circle_outline:current?Icons.arrow_circle_right_outlined:Icons.circle_outlined,
              color:done?tokens.statusPositive:null),
            const SizedBox(width:ShehnatSpace.space1),
            Expanded(child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
              Text(kycSectionLabel(copy,section),style:text.bodyMedium?.copyWith(color:tokens.ink,fontWeight:FontWeight.w700)),
              Wrap(spacing:ShehnatSpace.space1,children:[
                Text(status,style:text.bodySmall?.copyWith(color:tokens.inkMuted)),
                Text(action,style:text.bodySmall?.copyWith(color:tokens.accentText,fontWeight:FontWeight.w700)),
              ]),
            ])),
          ])));
    }
    return ShehnatPanel(title:copy.kycJourneyTitle,child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Semantics(liveRegion:true,child:Text(copy.kycJourneyProgress(count,total),
          key:const Key('kyc-preparation-progress'))),
        const SizedBox(height:ShehnatSpace.space1),
        LinearProgressIndicator(value:count/total),
        const SizedBox(height:ShehnatSpace.space1),
        Text(copy.kycNextStep(kycSectionLabel(copy,next)),key:const Key('kyc-next-step')),
        for(final section in KycSection.values)row(section),
      ]));
  }
}
