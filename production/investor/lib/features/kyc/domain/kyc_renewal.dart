import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/json_read.dart';
import 'kyc_data.dart';

/// The approved ID's date and the latest renewal, as the server records them.
final class KycRenewal {
  KycRenewal.fromJson(Map<String, dynamic> json)
    : idExpiryDate = optString(json, 'idExpiryDate'),
      canSubmit = json['canSubmit'] == true,
      status = optString(json, 'status'),
      decisionReason = optString(json, 'decisionReason'),
      prepared = {
        for (final item in json['preparedDocuments'] as List? ?? const [])
          '${item['documentType']}': KycEvidence(
            '${item['documentType']}',
            '${item['documentVersionId']}',
            '${item['filename']}',
          ),
      };

  final String? idExpiryDate, status, decisionReason;
  final bool canSubmit;

  /// Files Shehnat staff uploaded for this renewal; the investor confirms them.
  final Map<String, KycEvidence> prepared;

  int? _daysLeft(DateTime now) {
    final date = DateTime.tryParse(idExpiryDate ?? '');
    return date == null
        ? null
        : DateTime.utc(date.year, date.month, date.day)
              .difference(DateTime.utc(now.year, now.month, now.day))
              .inDays;
  }

  /// An ID is valid through its expiry date.
  bool isExpired(DateTime now) => (_daysLeft(now) ?? 0) < 0;
  bool isDue(DateTime now) => (_daysLeft(now) ?? 31) <= 30;
  bool needsAction(DateTime now) =>
      isDue(now) || status == 'returned' || status == 'rejected';
}

final class KycRenewalDraft {
  const KycRenewalDraft({
    required this.idType,
    required this.idNumber,
    required this.idExpiryDate,
    required this.evidence,
  });

  static const idTypes = [
    'passport',
    'national_id',
    'drivers_licence',
    'residence_permit',
  ];

  final String? idType;
  final String idNumber, idExpiryDate;
  final Map<String, KycEvidence> evidence;

  String? validate(DateTime now) {
    const copy = InvestorStrings();
    if (!idTypes.contains(idType)) return copy.selectAnIdentityDocumentType;
    if (idNumber.trim().isEmpty) {
      return copy.checkTheseFields(copy.identificationNumber);
    }
    final date = DateTime.tryParse(idExpiryDate);
    if (date == null ||
        date.toIso8601String().substring(0, 10) != idExpiryDate) {
      return copy.enterTheIdExpiryDate;
    }
    if (date.isBefore(DateTime(now.year, now.month, now.day))) {
      return copy.thisIdHasExpired;
    }
    if (evidence['photo_id'] == null || evidence['proof_of_address'] == null) {
      return copy.renewalNeedsBothFiles;
    }
    return null;
  }

  Map<String, dynamic> payload() => {
    'idType': idType,
    'idNumber': idNumber.trim(),
    'idExpiryDate': idExpiryDate,
    'documentVersionIds': [
      evidence['photo_id']!.versionId,
      evidence['proof_of_address']!.versionId,
    ],
  };
}
