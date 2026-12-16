import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/participation/submission.dart';

import 'demo_rules.dart';

// New food-only seed namespace; leave the old synthetic ledger intact.
const demoKeyPrefix = 'shehnat.demo.v2.';
const demoStateKey = '${demoKeyPrefix}state';
const demoActiveKey = '${demoKeyPrefix}active';
String demoPrefixFor(String accountId) => '${demoKeyPrefix}account.${Uri.encodeComponent(accountId)}.';

/// A fixed investor. Nothing to restore, authenticate or sign out of.
final class DemoSessionRepository implements SessionRepository {
  const DemoSessionRepository();
  static const _account = SessionAccount(
    accountId: demoAccountId,
    credential: 'demo',
  );
  @override
  Future<SessionAccount?> restore() async => _account;
  @override
  Future<SessionAccount> authenticate(String credential) async => _account;
  @override
  Future<void> signOut() async {}
}

class DemoPendingStore implements PendingStore {
  const DemoPendingStore(this.prefs, {this.prefix = demoKeyPrefix});
  final SharedPreferences prefs;
  final String prefix;
  String _key(String account, String listing) =>
      '${prefix}pending.$account.$listing';
  @override
  Future<PendingContribution?> read(String account, String listing) async {
    final raw = prefs.getString(_key(account, listing));
    return raw == null ? null : PendingContribution.decode(raw);
  }

  @override
  Future<void> write(
    String account,
    String listing,
    PendingContribution p,
  ) async {
    await prefs.setString(_key(account, listing), p.encode());
  }

  @override
  Future<void> clear(String account, String listing) async {
    await prefs.remove(_key(account, listing));
  }
}

class DemoWithdrawalStore implements WithdrawalStore {
  const DemoWithdrawalStore(this.prefs, {this.prefix = demoKeyPrefix});
  final SharedPreferences prefs;
  final String prefix;
  String _key(String account) => '${prefix}withdrawal.$account';
  @override
  Future<WithdrawalIntent?> read(String account) async {
    final raw = prefs.getString(_key(account));
    return raw == null ? null : WithdrawalIntent.decode(raw);
  }

  @override
  Future<void> write(String account, WithdrawalIntent intent) async {
    await prefs.setString(_key(account), intent.encode());
  }

  @override
  Future<void> clear(String account) async {
    await prefs.remove(_key(account));
  }
}

/// Picking a file in the demo never opens the user's own files.
Future<XFile?> demoPickFile({
  List<XTypeGroup> acceptedTypeGroups = const [],
}) async => XFile.fromData(
  Uint8List.fromList(
    '%PDF-1.4\n% Shehnat demo sample document\n%%EOF'.codeUnits,
  ),
  name: 'demo-document.pdf',
  path: 'demo-document.pdf',
  mimeType: 'application/pdf',
);
