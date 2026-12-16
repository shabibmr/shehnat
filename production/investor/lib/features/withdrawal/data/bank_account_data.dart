import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'dart:convert';
import 'dart:typed_data';

import 'package:shehnat_investor/models/json_read.dart';

/// One of the signed-in party's own accounts. The server never returns the
/// full account number.
class OwnBankAccount {
  OwnBankAccount.fromJson(Map<String, dynamic> json)
    : id = reqString(json, 'id'),
      bankName = reqString(json, 'bankName'),
      holderName = reqString(json, 'accountHolderName'),
      bankBranch = optString(json,'bankBranch'),
      lastFour = optString(json, 'lastFour'),
      status = reqString(json, 'status'),
      decisionReason = optString(json, 'decisionReason'),
      version = reqInt(json, 'version'),
      isDefault = json.containsKey('isDefault') ? reqBool(json, 'isDefault') : null,
      verificationHistory = List.unmodifiable(json.containsKey('verificationHistory')
        ? reqItems({'items':json['verificationHistory']}, BankVerificationEvent.fromJson)
        : <BankVerificationEvent>[]),
      verificationHistoryHasMore = json.containsKey('verificationHistoryHasMore')
        ? reqBool(json, 'verificationHistoryHasMore') : false {
    if (id.isEmpty || version < 1 ||
        !const {'pending','verified','rejected','returned'}.contains(status) ||
        (lastFour != null && !RegExp(r'^[A-Z0-9]{1,4}$').hasMatch(lastFour!))) {
      throw const FormatException('Invalid bank account projection');
    }
    if (verificationHistory.length > 20 ||
        (verificationHistoryHasMore && verificationHistory.length != 20)) {
      throw const FormatException('Invalid bank verification history');
    }
    for (var i=0;i<verificationHistory.length;i++) {
      final event=verificationHistory[i];
      if(event.version>version || (i>0 && event.version>=verificationHistory[i-1].version)) {
        throw const FormatException('Invalid bank verification history version');
      }
    }
  }

  final String id, bankName, holderName, status;
  final String? lastFour, decisionReason, bankBranch;
  final int version;
  final bool? isDefault;
  final List<BankVerificationEvent> verificationHistory;
  final bool verificationHistoryHasMore;

  String get statusLabel => switch (status) {
    'verified' => const InvestorStrings().verified,
    'rejected' => const InvestorStrings().rejected,
    'returned' => const InvestorStrings().returnedForCorrection,
    _ => const InvestorStrings().waitingForVerification,
  };
}

class BankVerificationEvent {
  BankVerificationEvent.fromJson(Map<String,dynamic> json)
    : event=reqString(json,'event'), recordedAt=reqString(json,'recordedAt'),
      version=reqInt(json,'version') {
    if (!const {'bank_account.add','bank_account.resubmit','bank_account.verify',
        'bank_account.reject','bank_account.return','bank_account.remove'}.contains(event) ||
        version<1 || DateTime.tryParse(recordedAt)==null) {
      throw const FormatException('Invalid bank verification event');
    }
  }
  final String event,recordedAt;
  final int version;
  String get label=>switch(event){
    'bank_account.add'=>const InvestorStrings().submittedForVerification,
    'bank_account.resubmit'=>const InvestorStrings().resubmittedForVerification,
    'bank_account.verify'=>const InvestorStrings().verified,
    'bank_account.reject'=>const InvestorStrings().rejected,
    'bank_account.return'=>const InvestorStrings().returnedForCorrection,
    'bank_account.remove'=>const InvestorStrings().removed,
    _=>throw StateError('Unknown bank verification event'),
  };
}

class BankDetailsException implements Exception {
  const BankDetailsException(this.code);
  final String code;
}

// Same maintained set as validIban in production/backend/src/bank-accounts.ts.
RegExp? _nationalIban(String country) => switch (country) {
  'AE' => RegExp(r'^AE[0-9]{21}$'),
  'GB' => RegExp(r'^GB[0-9]{2}[A-Z]{4}[0-9]{14}$'),
  'DE' => RegExp(r'^DE[0-9]{20}$'),
  'SA' => RegExp(r'^SA[0-9]{4}[A-Z0-9]{18}$'),
  'BH' => RegExp(r'^BH[0-9]{2}[A-Z]{4}[A-Z0-9]{14}$'),
  'QA' => RegExp(r'^QA[0-9]{2}[A-Z]{4}[A-Z0-9]{21}$'),
  'KW' => RegExp(r'^KW[0-9]{2}[A-Z]{4}[A-Z0-9]{22}$'),
  'OM' => RegExp(r'^OM[0-9]{2}[A-Z0-9]{19}$'),
  _ => null,
};

class NewBankAccount {
  const NewBankAccount({
    required this.countryId,
    required this.bankName,
    required this.holderName,
    this.bankBranch = '',
    required this.iban,
    required this.accountNumber,
    required this.swiftCode,
    required this.proofName,
    required this.proofBytes,
  });

  final String countryId, bankName, holderName, bankBranch, iban, accountNumber, swiftCode, proofName;
  final Uint8List proofBytes;

  // Mirror bank-accounts.ts validIban: generic structure, the maintained
  // national formats, then mod-97. Country eligibility and ownership stay
  // server-authoritative. Unlisted countries keep the generic checks.
  void validateDetails() {
    if ([bankName, holderName].any((value) => value.trim().isEmpty || value.trim().runes.length > 200)) {
      throw const BankDetailsException('invalid_bank_names');
    }
    String compact(String value) => value.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();
    final normalizedIban = compact(iban);
    final number = compact(accountNumber);
    final swift = compact(swiftCode);
    if (normalizedIban.isEmpty && number.isEmpty) {
      throw const BankDetailsException('account_number_or_iban_required');
    }
    if (normalizedIban.isNotEmpty) {
      if (!RegExp(r'^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$').hasMatch(normalizedIban)) {
        throw const BankDetailsException('invalid_iban');
      }
      final national = _nationalIban(normalizedIban.substring(0, 2));
      if (national != null && !national.hasMatch(normalizedIban)) {
        throw const BankDetailsException('invalid_iban');
      }
      var remainder = 0;
      for (final ch in (normalizedIban.substring(4) + normalizedIban.substring(0, 4)).split('')) {
        for (final digit in int.parse(ch, radix: 36).toString().split('')) {
          remainder = (remainder * 10 + int.parse(digit)) % 97;
        }
      }
      if (remainder != 1) {
        throw const BankDetailsException('invalid_iban');
      }
    }
    if (number.isNotEmpty && !RegExp(r'^[A-Z0-9]{4,34}$').hasMatch(number)) {
      throw const BankDetailsException('invalid_account_number');
    }
    if (!RegExp(r'^[A-Z]{6}[A-Z0-9]{2}([A-Z0-9]{3})?$').hasMatch(swift)) {
      throw const BankDetailsException('invalid_swift_code');
    }
  }

  Map<String, dynamic> proofUpload() {
    final extension = proofName.contains('.') ? proofName.split('.').last.toLowerCase() : '';
    final mime = switch (extension) {
      'pdf' => 'application/pdf',
      'png' => 'image/png',
      'jpg' || 'jpeg' => 'image/jpeg',
      _ => throw const FormatException('Unsupported bank proof type'),
    };
    if (proofName.length > 200 || proofBytes.isEmpty || proofBytes.length > 5 * 1024 * 1024) {
      throw const FormatException('Invalid bank proof size or name');
    }
    return {
      'documentType': 'bank_proof',
      'mimeType': mime,
      'filename': proofName,
      'base64': base64Encode(proofBytes),
    };
  }

  Map<String, dynamic> body(String proofDocumentVersionId) => {
    'bankCountryId': countryId,
    'bankName': bankName.trim(),
    'accountHolderName': holderName.trim(),
    if (bankBranch.trim().isNotEmpty) 'bankBranch': bankBranch.trim(),
    if (iban.trim().isNotEmpty) 'iban': iban.trim(),
    if (accountNumber.trim().isNotEmpty) 'accountNumber': accountNumber.trim(),
    'swiftCode': swiftCode.trim(),
    'proofDocumentVersionId': proofDocumentVersionId,
  };
}
