/// Account, party and Deal Broker role policy (DBR-010, DB-006).
///
/// One shared SHEHNAT party per customer account. The Deal Broker (legacy
/// "manager") role is a distinct party role with its own permissions; an
/// Investor role or approved KYC on the same party never grants broker access.
/// The server remains authoritative: this policy only denies or routes.
enum AccountAccess {
  /// Verified provider identity without a SHEHNAT account; may register.
  registrationRequired,
  /// Active customer without a Deal Broker role or registration in progress.
  roleSelection,
  /// Deal Broker role requested; KYC and/or registration still outstanding.
  onboarding,
  approved,
  /// Party or Deal Broker role suspended: no workspace, no new actions.
  suspended,
  locked,
}

/// Status of the party_roles row with role_code = 'manager'.
enum BrokerRoleStatus { none, pending, active, suspended, revoked, rejected, unknown }

BrokerRoleStatus parseBrokerRole(Object? value) => switch (value) {
      null => BrokerRoleStatus.none,
      'pending' => BrokerRoleStatus.pending,
      'active' => BrokerRoleStatus.active,
      'suspended' => BrokerRoleStatus.suspended,
      'revoked' => BrokerRoleStatus.revoked,
      'rejected' => BrokerRoleStatus.rejected,
      _ => BrokerRoleStatus.unknown,
    };

/// Permission granted only through an active Deal Broker role.
const brokerListingPermission = 'listing.create';

bool _nonEmpty(Object? value) => value is String && value.trim().isNotEmpty;

/// Raw own-account reads: GET /api/v1/me, /me/party, /me/manager-profile and
/// (only when no broker role exists) /me/applications items.
final class AccountFacts {
  const AccountFacts({required this.account, required this.party,
      required this.managerProfile, this.applications});
  final Map<String, dynamic> account, party, managerProfile;
  final List<Object?>? applications;
}

/// Pure decision used by the data layer after reading [AccountFacts].
AccountAccess decideAccountAccess(AccountFacts facts) {
  final account = facts.account, party = facts.party;
  if (account['accountType'] != 'customer' || !_nonEmpty(account['id']) ||
      !_nonEmpty(account['partyId']) || party['id'] != account['partyId']) {
    return AccountAccess.locked;
  }
  if (party['status'] == 'suspended') return AccountAccess.suspended;
  if (party['status'] != 'active') return AccountAccess.locked;
  final role = parseBrokerRole(facts.managerProfile['role']);
  switch (role) {
    case BrokerRoleStatus.suspended:
      return AccountAccess.suspended;
    case BrokerRoleStatus.revoked || BrokerRoleStatus.unknown:
      return AccountAccess.locked;
    case BrokerRoleStatus.active:
      final permissions = account['permissions'];
      return party['kyc_status'] == 'approved' &&
              facts.managerProfile['profile'] is Map &&
              permissions is List && permissions.contains(brokerListingPermission)
          ? AccountAccess.approved : AccountAccess.onboarding;
    case BrokerRoleStatus.pending || BrokerRoleStatus.rejected:
      return AccountAccess.onboarding;
    case BrokerRoleStatus.none:
      final applications = facts.applications;
      if (applications == null) return AccountAccess.locked;
      final brokerApplication = applications.any((a) => a is Map &&
          a['application_type'] == 'manager_registration' && a['status'] != 'withdrawn');
      return brokerApplication ? AccountAccess.onboarding : AccountAccess.roleSelection;
  }
}

/// Field rules match POST /api/v1/auth/register (firstName 1-100,
/// displayName 1-200 after trimming).
enum AccountNameError { firstNameRequired, firstNameTooLong, displayNameRequired, displayNameTooLong }

AccountNameError? validateAccountName(String firstName, String displayName) {
  final first = firstName.trim(), display = displayName.trim();
  if (first.isEmpty) return AccountNameError.firstNameRequired;
  if (first.length > 100) return AccountNameError.firstNameTooLong;
  if (display.isEmpty) return AccountNameError.displayNameRequired;
  if (display.length > 200) return AccountNameError.displayNameTooLong;
  return null;
}
