import 'dart:convert';
import 'dart:typed_data';
import '../../../core/data/api_client.dart';

typedef BankPost = Future<Map<String, dynamic>> Function(String path, Map<String, dynamic> body);

/// One of the broker's own accounts. The server never returns the full number.
class BankAccount {
  BankAccount.fromJson(Map<String, dynamic> json)
    : id = json['id'] as String,
      bankName = json['bankName'] as String,
      lastFour = json['lastFour'] as String?,
      status = json['status'] as String,
      decisionReason = json['decisionReason'] as String?,
      version = json['version'] as int;

  final String id, bankName, status;
  final String? lastFour, decisionReason;
  final int version;
}

class BankAccountsSnapshot {
  const BankAccountsSnapshot(this.accounts, this.nextCursor, this.countries);
  final List<BankAccount> accounts;
  final String? nextCursor;
  final List<({String id, String name})> countries;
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
}

final class BankAccountRepository {
  const BankAccountRepository(this.api, this.post);
  final BrokerApiClient api;
  final BankPost post;

  bool get isCurrent => api.session.isCurrent;

  static const _path = '/api/v1/me/bank-accounts';

  Future<(List<BankAccount>, String?)> page([String? after]) async {
    final result = await api.get(after == null ? _path : '$_path?after=${Uri.encodeQueryComponent(after)}');
    return (
      [for (final item in result['items'] as List) BankAccount.fromJson(Map<String, dynamic>.from(item as Map))],
      result['nextCursor'] as String?,
    );
  }

  Future<BankAccountsSnapshot> load() async {
    final (accounts, next) = await page();
    final countries = await api.get('/api/v1/meta/countries');
    return BankAccountsSnapshot(accounts, next, [
      for (final c in countries['items'] as List) (id: (c as Map)['id'] as String, name: c['name'] as String),
    ]);
  }

  /// Uploads the proof, then submits the account. Submitting the same details
  /// again is safe: the server returns the account it already holds.
  Future<void> add(NewBankAccount account) async {
    final extension = account.proofName.split('.').last.toLowerCase();
    final upload = await post('/api/v1/me/documents', {
      'documentType': 'bank_proof',
      'filename': account.proofName,
      'mimeType': switch (extension) {
        'pdf' => 'application/pdf',
        'png' => 'image/png',
        _ => 'image/jpeg',
      },
      'base64': base64Encode(account.proofBytes),
    });
    await post(_path, {
      'bankCountryId': account.countryId,
      'bankName': account.bankName.trim(),
      'accountHolderName': account.holderName.trim(),
      if (account.iban.trim().isNotEmpty) 'iban': account.iban.trim(),
      if (account.accountNumber.trim().isNotEmpty) 'accountNumber': account.accountNumber.trim(),
      'swiftCode': account.swiftCode.trim(),
      'proofDocumentVersionId': upload['documentVersionId'] as String,
    });
  }

  Future<void> remove(BankAccount account) async {
    await post('$_path/${account.id}/remove', {'version': account.version});
  }
}
