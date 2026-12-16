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
    final snapshot = state.snapshot;
    if (snapshot == null || snapshot.application?.canSubmit != true ||
        state.requiresReload || state.confirmed) {
      return const KycJourney({});
    }
    bool fields(List<String> keys) => keys.every((k) =>
      draft.value(k).isNotEmpty && draft.value(k).length <= KycDraft.limits[k]!);
    final countries = snapshot.countries.map((country) => country.id).toSet();
    final photo = state.evidence['photo_id'];
    final address = state.evidence['proof_of_address'];
    final legalIds = snapshot.legal.items.map((doc) => doc.id).toSet();
    return KycJourney(Set.unmodifiable({
      if (fields(['firstName','lastName','dateOfBirth','mobile']) &&
          countries.contains(draft.nationality)) KycSection.personal,
      if (fields(['line1','city']) && countries.contains(draft.residence)) KycSection.address,
      if (fields(['occupation','sourceOfFunds'])) KycSection.financial,
      if (fields(['idNumber']) &&
          const {'passport','national_id','drivers_licence','residence_permit'}.contains(draft.idType) &&
          photo != null && address != null && photo.type == 'photo_id' &&
          address.type == 'proof_of_address' && photo.versionId.isNotEmpty &&
          address.versionId.isNotEmpty && photo.versionId != address.versionId)
        KycSection.evidence,
      if (snapshot.legal.ready && legalIds.length == 2 &&
          state.accepted.length == 2 && state.accepted.containsAll(legalIds))
        KycSection.legal,
    }));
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

/// The section links navigate only within the current in-memory form.
class VerificationStepper extends StatelessWidget {
  const VerificationStepper({super.key,required this.journey,required this.onSection});
  final KycJourney journey;
  final ValueChanged<KycSection>? onSection;

  @override
  Widget build(BuildContext context) {
    final copy = InvestorStrings.of(context);
    final tokens = ShehnatTokens.of(context);
    final total = KycJourney.preparation.length;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ShehnatSectionHeader(title:copy.kycJourneyTitle),
      Text(copy.kycJourneyHint),
      const SizedBox(height: ShehnatSpace.space1),
      Semantics(liveRegion: true, child: Text(
        copy.kycJourneyProgress(journey.entered.length,total),
        key: const Key('kyc-preparation-progress'))),
      const SizedBox(height: ShehnatSpace.space1),
      LinearProgressIndicator(value: journey.entered.length / total),
      for (final section in KycSection.values)
        Padding(padding: const EdgeInsets.only(top: ShehnatSpace.space1),
          child: OutlinedButton(
            key: ValueKey('kyc-step-${section.name}'),
            onPressed: onSection == null ? null : () => onSection!(section),
            style: OutlinedButton.styleFrom(minimumSize: const Size(48,48)),
            child: Row(children: [
              ExcludeSemantics(child: Icon(journey.entered.contains(section)
                  ? Icons.check_circle_outline : Icons.radio_button_unchecked,
                color: tokens.ink, size: 20)),
              const SizedBox(width: ShehnatSpace.space1),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [
                Text(kycSectionLabel(copy,section)),
                Text(section == KycSection.review ? copy.kycReviewPending :
                  !journey.entered.contains(section) ? copy.kycNeedsAttention :
                  section == KycSection.evidence ? copy.kycEvidenceSelected :
                  section == KycSection.legal ? copy.kycLegalSelected : copy.kycFieldsEntered,
                  style: Theme.of(context).textTheme.bodySmall),
              ])),
            ]),
          )),
    ]);
  }
}
