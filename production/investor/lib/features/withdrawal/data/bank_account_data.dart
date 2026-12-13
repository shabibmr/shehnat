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
      lastFour = optString(json, 'lastFour'),
      status = reqString(json, 'status'),
      decisionReason = optString(json, 'decisionReason'),
      version = reqInt(json, 'version') {
    if (id.isEmpty || version < 1 ||
        !const {'pending', 'verified', 'rejected'}.contains(status) ||
        (lastFour != null && !RegExp(r'^[A-Z0-9]{1,4}

  final String id, bankName, holderName, status;
  final String? lastFour, decisionReason;
  final int version;

  String get statusLabel => switch (status) {
    'verified' => 'Verified',
    'rejected' => 'Rejected',
    _ => 'Waiting for verification',
  };
}

class NewBankAccount {
  const NewBankAccount({
    required this.countryId,
    required this.bankName,
    required this.holderName,
    required this.iban,
    required this.accountNumber,
    required this.swiftCode,
    required this.proofName,
    required this.proofBytes,
  });

  final String countryId, bankName, holderName, iban, accountNumber, swiftCode, proofName;
  final Uint8List proofBytes;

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
    if (iban.trim().isNotEmpty) 'iban': iban.trim(),
    if (accountNumber.trim().isNotEmpty) 'accountNumber': accountNumber.trim(),
    'swiftCode': swiftCode.trim(),
    'proofDocumentVersionId': proofDocumentVersionId,
  };
}
).hasMatch(lastFour!))) {
      throw const FormatException('Invalid bank account projection');
    }
  }

  final String id, bankName, holderName, status;
  final String? lastFour, decisionReason;
  final int version;

  String get statusLabel => switch (status) {
    'verified' => 'Verified',
    'rejected' => 'Rejected',
    _ => 'Waiting for verification',
  };
}

class NewBankAccount {
  const NewBankAccount({
    required this.countryId,
    required this.bankName,
    required this.holderName,
    required this.iban,
    required this.accountNumber,
    required this.swiftCode,
    required this.proofName,
    required this.proofBytes,
  });

  final String countryId, bankName, holderName, iban, accountNumber, swiftCode, proofName;
  final Uint8List proofBytes;

  Map<String, dynamic> proofUpload() {
    final extension = proofName.split('.').last.toLowerCase();
    return {
      'documentType': 'bank_proof',
      'mimeType': switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      },
      'filename': proofName,
      'base64': base64Encode(proofBytes),
    };
  }

  Map<String, dynamic> body(String proofDocumentVersionId) => {
    'bankCountryId': countryId,
    'bankName': bankName.trim(),
    'accountHolderName': holderName.trim(),
    if (iban.trim().isNotEmpty) 'iban': iban.trim(),
    if (accountNumber.trim().isNotEmpty) 'accountNumber': accountNumber.trim(),
    'swiftCode': swiftCode.trim(),
    'proofDocumentVersionId': proofDocumentVersionId,
  };
}
