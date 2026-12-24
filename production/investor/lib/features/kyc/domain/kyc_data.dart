import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/registration/legal_documents.dart';

final class KycCountry {
  const KycCountry(this.id, this.name);
  final String id, name;
}

final class KycSnapshot {
  const KycSnapshot(this.applications, this.countries, this.legal, this.profile, {this.recovered = const []});
  final List<KycApplication> applications;
  final List<KycCountry> countries;
  final LegalDocuments legal;
  final Map<String, dynamic> profile;
  final List<KycEvidence> recovered;
  KycApplication? get application => applications.isEmpty ? null : applications.first;
}

final class KycEvidence {
  const KycEvidence(this.type, this.versionId, this.filename);
  final String type, versionId, filename;
}

final class KycDraft {
  const KycDraft(this.fields, this.nationality, this.residence, this.idType);
  final Map<String, String> fields;
  final String? nationality, residence, idType;
  static const limits = {'firstName':100,'lastName':100,'dateOfBirth':10,'mobile':16,
    'line1':250,'city':100,'line2':250,'region':100,'postalCode':20,
    'occupation':200,'sourceOfFunds':200,'idNumber':200,'idExpiryDate':10};
  String value(String key) => (fields[key] ?? '').trim();

  String? validate(KycSnapshot snapshot, DateTime today) {
    const copy = InvestorStrings();
    final labels = {'firstName':copy.firstName,'lastName':copy.lastName,'dateOfBirth':copy.dateOfBirth,
      'mobile':copy.mobileNumber,'line1':copy.addressLine,'line2':copy.addressLine2,'city':copy.city,
      'region':copy.region,'postalCode':copy.postalCode,'occupation':copy.occupation,
      'sourceOfFunds':copy.sourceOfFunds,'idNumber':copy.identificationNumber,'idExpiryDate':copy.idExpiryDate};
    final wrong = [
      for (final entry in limits.entries)
        if (value(entry.key).length > entry.value ||
            (value(entry.key).isEmpty && !const {'line2','region','postalCode'}.contains(entry.key)))
          labels[entry.key]!,
    ];
    if (wrong.isNotEmpty) return copy.checkTheseFields(wrong.join(', '));
    if (!RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(value('mobile'))) return const InvestorStrings().useAnInternationalMobileNumber;
    final raw = value('dateOfBirth');
    final date = DateTime.tryParse(raw);
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(raw) || date == null ||
        date.toIso8601String().substring(0,10) != raw ||
        date.isAfter(DateTime(today.year-18,today.month,today.day))) {
      return const InvestorStrings().enterAValidDateOf;
    }
    final ids = snapshot.countries.map((c) => c.id).toSet();
    if (!ids.contains(nationality) || !ids.contains(residence)) return const InvestorStrings().selectNationalityAndResidence;
    if (!const {'passport','national_id','drivers_licence','residence_permit'}.contains(idType)) return const InvestorStrings().selectAnIdentityDocumentType;
    final expiryText = value('idExpiryDate');
    final expiry = DateTime.tryParse(expiryText);
    if (expiry == null || expiry.toIso8601String().substring(0,10) != expiryText) {
      return const InvestorStrings().enterTheIdExpiryDate;
    }
    // An ID stays valid through its expiry date.
    if (expiry.isBefore(DateTime(today.year,today.month,today.day))) {
      return const InvestorStrings().thisIdHasExpired;
    }
    return null;
  }

  Map<String,dynamic> payload(KycSnapshot snapshot, Map<String,KycEvidence> evidence, Set<String> accepted) {
    final app = snapshot.application;
    final error = validate(snapshot, DateTime.now());
    if (error != null) throw StateError(error);
    if (app == null || !app.canSubmit) throw StateError('Application not editable');
    final ids = snapshot.legal.items.map((d) => d.id).toSet();
    if (!snapshot.legal.ready || accepted.length != 2 || !accepted.containsAll(ids)) {
      throw StateError('Review and accept both current documents');
    }
    final photo = evidence['photo_id'];
    final address = evidence['proof_of_address'];
    if (photo == null || address == null || photo.type != 'photo_id' || address.type != 'proof_of_address' ||
        photo.versionId.isEmpty || address.versionId.isEmpty || photo.versionId == address.versionId) {
      throw StateError('Two distinct scanned documents are required');
    }
    return {
      for(final key in ['firstName','lastName','mobile','dateOfBirth','occupation','sourceOfFunds','idNumber','idExpiryDate']) key:value(key),
      'nationalityId':nationality,'residenceId':residence,'idType':idType,
      'address':{for(final key in ['line1','city','line2','region','postalCode']) if(value(key).isNotEmpty) key:value(key)},
      'version':app.version,'legalDocumentIds':ids.toList(),
      'documentVersionIds':[photo.versionId,address.versionId],'acknowledged':true,
    };
  }
}
