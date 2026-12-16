import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/profile/presentation/local_appearance_preferences.dart';
import 'package:shehnat_ui/shehnat_ui.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;
import 'profile_widget_test.dart' show revealProfile;

void main() {
  testWidgets('appearance changes theme without changing profile or financial commands',
      (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester, fixture);
    router.go('/profile');
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('local-mint-appearance'));
    await revealProfile(tester, toggle);
    expect(find.byType(LocalAppearancePanel), findsOneWidget);
    expect(ShehnatTokens.of(tester.element(toggle)).bg, ShehnatTokens.light.bg);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(ShehnatTokens.of(tester.element(toggle)).bg, ShehnatTokens.mint.bg);
    expect(find.text('English'), findsOneWidget);
    expect(fixture.profilePatches, isEmpty);
    expect(fixture.postedKeys, isEmpty);
    expect(router.routeInformationProvider.value.uri.path, '/profile');
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(ShehnatTokens.of(tester.element(toggle)).bg, ShehnatTokens.light.bg);
  });
}
