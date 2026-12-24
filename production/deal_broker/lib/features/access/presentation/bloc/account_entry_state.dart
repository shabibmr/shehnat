import '../../domain/account_access.dart';

enum AccountEntryStatus { idle, submitting, cancelled, failed }

final class AccountEntryState {
  const AccountEntryState({this.status = AccountEntryStatus.idle, this.nameError});
  final AccountEntryStatus status;
  final AccountNameError? nameError;
  bool get submitting => status == AccountEntryStatus.submitting;
}
