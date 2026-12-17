import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_deal_broker/features/onboarding/presentation/broker_onboarding_page.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'support/onboarding_server.dart';

void main() {
  Future<void> pump(WidgetTester tester, OnboardingServer server, {String code = agreementCode}) async {
    tester.view.physicalSize = const Size(1200, 6000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(theme: shehnatTheme(), home: BrokerOnboardingPage(
        repository: server.repository(code: code), isCurrent: () => true, onRefreshAccess: () {})));
    await tester.pumpAndSettle();
  }

  testWidgets('without a published agreement the trader submit stays disabled', (tester) async {
    final server = OnboardingServer();
    await pump(tester, server, code: '');
    expect(find.textContaining('agreement has not been published'), findsOneWidget);
    expect(find.text('Trading registration not started.'), findsNothing);
    expect(find.textContaining('Draft. Complete the details'), findsOneWidget);
    await tester.tap(find.text('Submit trading registration'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check:'), findsOneWidget);
    expect(server.count('POST', '/manager-applications/'), 0);
  });

  testWidgets('published agreement must be read before it can be accepted', (tester) async {
    await pump(tester, OnboardingServer());
    final accept = find.widgetWithText(ShehnatButton, 'Accept this agreement revision');
    expect(tester.widget<ShehnatButton>(accept).onPressed, isNull);
    await tester.tap(find.text('Read agreement'));
    await tester.pumpAndSettle();
    expect(find.text('Synthetic agreement text'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(tester.widget<ShehnatButton>(accept).onPressed, isNotNull);
  });

  testWidgets('company path explains the missing submission contract', (tester) async {
    await pump(tester, OnboardingServer());
    await tester.tap(find.text('Individual trader'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Trading company').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('Company submission is not available yet'), findsOneWidget);
    expect(find.text('Submit trading registration'), findsNothing);
    expect(find.text('Authorized signatory name'), findsOneWidget);
  });
}
