import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_state.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/models/records.dart';
import 'package:shehnat_investor/widgets/investor_companion.dart';

AccessReady access(String kyc, {String status = 'active', String? firstName = 'Amina', String displayName = 'Amina Example'}) =>
    AccessReady(
      const Account(id: 'account-a', accountType: 'customer', partyId: 'party-a', permissions: []),
      Party(id: 'party-a', firstName: firstName, lastName: null,
        displayName: displayName, preferredLanguage: null,
        status: status, kycStatus: kyc, version: 1),
    );

void main() {
  test('companion maps authoritative verification states without granting permissions', () {
    const cases = {
      'not_submitted': CompanionStatus.verification,
      'draft': CompanionStatus.verification,
      'expired': CompanionStatus.verification,
      'pending': CompanionStatus.review,
      'submitted': CompanionStatus.review,
      'under_review': CompanionStatus.review,
      'returned': CompanionStatus.correction,
      'rejected': CompanionStatus.restricted,
      'withdrawn': CompanionStatus.restricted,
      'approved': CompanionStatus.ready,
      'unexpected': CompanionStatus.unavailable,
    };
    for (final entry in cases.entries) {
      final source = access(entry.key);
      final view = CompanionPresentation.fromAccess(source, 'account-a');
      expect(view.status, entry.value);
      expect(source.canInvest, isFalse);
    }
    expect(CompanionPresentation.fromAccess(access('approved', status: 'suspended'), 'account-a').status, CompanionStatus.restricted);
    expect(CompanionPresentation.fromAccess(access('approved', status: 'pending'), 'account-a').status, CompanionStatus.restricted);
  });

  test('missing or changed session cannot reveal an old account name', () {
    for (final id in [null, 'account-b']) {
      final view = CompanionPresentation.fromAccess(access('approved'), id);
      expect(view.name, isNull);
      expect(view.status, CompanionStatus.unavailable);
      expect(view.showVerification, isFalse);
    }
    expect(CompanionPresentation.fromAccess(const AccessLoading(), 'account-a').status, CompanionStatus.checking);
    expect(CompanionPresentation.fromAccess(const AccessUnavailable(), 'account-a').name, isNull);
    expect(CompanionPresentation.fromAccess(access('approved', firstName: ' ', displayName: ' Investor '), 'account-a').name, 'Investor');
    expect(CompanionPresentation.fromAccess(access('approved', firstName: null, displayName: ' '), 'account-a').name, isNull);
  });

  test('welcome and financial copy retain loss and scope distinctions', () {
    const copy = InvestorStrings();
    expect(copy.welcomeRisk, contains('not guaranteed'));
    expect(copy.welcomeRisk, contains('lose some or all'));
    expect(copy.stepEarn, 'Settlement');
    expect(copy.portfolioNet('10.00'), contains('Contributions after refunds'));
    expect(copy.withdrawalHoldsUsd('10.00'), contains('Money reserved for withdrawal'));
    expect(copy.portfolioScope, contains('not outstanding exposure'));
    expect(copy.requestStatusIsNotProof, contains('not proof of external payment'));
  });

  testWidgets('correction guidance wraps at 320 px and 200 percent text and only navigates', (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: shehnatTheme(),
      home: Scaffold(body: Align(alignment: Alignment.topLeft, child:
        SizedBox(width: 320, child: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(2)),
          child: SingleChildScrollView(child: ShehnatPersonalHeader(
            presentation: CompanionPresentation.fromAccess(access('returned'), 'account-a'),
            onViewVerification: () { tapped = true; },
          )),
        )),
      )),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('Welcome, Amina'), findsOneWidget);
    await tester.tap(find.text('View your verification'));
    expect(tapped, isTrue);
  });
}
