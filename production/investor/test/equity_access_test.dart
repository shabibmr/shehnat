import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/router/app_router.dart';
import 'package:shehnat_investor/session/session.dart';

AccessReady ready({
  Object? eligible = true,
  String kyc = 'approved',
  String status = 'active',
  String type = 'customer',
  String partyId = 'p',
}) => AccessReady(
  Account.fromJson({
    'id': 'a',
    'accountType': type,
    'partyId': partyId,
    'permissions': ['profile.own'],
  }),
  Party.fromJson({
    'id': 'p',
    'display_name': 'T',
    'status': status,
    'kyc_status': kyc,
    'version': 1,
    'equity_eligible': ?eligible,
  }),
);

void main() {
  test('equity access needs the server shareholder flag plus an active, KYC-approved customer', () {
    expect(ready().canAccessEquity, isTrue);
    expect(ready(eligible: false).canAccessEquity, isFalse);
    expect(ready(eligible: null).canAccessEquity, isFalse);
    expect(ready(eligible: 'true').canAccessEquity, isFalse);
    expect(ready(kyc: 'pending').canAccessEquity, isFalse);
    expect(ready(status: 'suspended').canAccessEquity, isFalse);
    expect(ready(type: 'staff').canAccessEquity, isFalse);
    expect(ready(partyId: 'other').canAccessEquity, isFalse);
    expect(const AccessLoading().canAccessEquity, isFalse);
    expect(const AccessUnavailable().canAccessEquity, isFalse);
  });

  test('every equity route is closed without server-confirmed access', () {
    const signedIn = Session.signedIn('t', equityPreview: true);
    for (final path in ['/profile/equity', '/profile/equity/capital', '/profile/equity/treasury']) {
      expect(accessRedirect(null, path), '/profile');
      expect(accessRedirect(const AccessLoading(), path), '/profile');
      expect(accessRedirect(const AccessUnavailable(), path), '/profile');
      expect(accessRedirect(ready(eligible: false), path), '/profile');
      expect(accessRedirect(ready(), path), isNull);
      expect(redirectFor(signedIn, path), '/profile');
      expect(redirectFor(signedIn, path, serverAccess: true), isNull);
    }
  });
}
