import 'package:shehnat_investor/models/records.dart';

sealed class AccessState {
  const AccessState();
  bool permits(String permission) => false;
  bool get canInvest => false;
  bool get canAccessEquity => false;
  bool get canOpenWalletCommands => false;
}
final class AccessLoading extends AccessState {
  const AccessLoading();
}
final class AccessUnavailable extends AccessState {
  const AccessUnavailable();
}
final class AccessReady extends AccessState {
  AccessReady(this.account,this.party):permissions=Set.unmodifiable(account.permissions);
  final Account account;
  final Party party;
  final Set<String> permissions;
  bool get active => account.accountType=='customer' && account.partyId==party.id && party.status=='active';
  @override
  bool permits(String permission) => active && permissions.contains(permission);
  @override
  bool get canOpenWalletCommands => active && party.kycStatus=='approved';
  @override
  bool get canInvest => permits('investment.create') && party.kycStatus=='approved';
  @override
  bool get canAccessEquity => active && party.kycStatus=='approved' && party.equityEligible;
}
