import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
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
  test('device preferences persist only non-sensitive appearance flags', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final cubit = PreferencesCubit(prefs: prefs);
    cubit.setMint(true);
    cubit.setMint(false);
    cubit.setMint(true);
    cubit.setReduceMotion(true);
    await cubit.close();
    expect(prefs.getKeys(), {'investor.appearance.mint', 'investor.appearance.reduceMotion'});
    final restored = PreferencesCubit(prefs: prefs);
    expect(restored.state.mint, isTrue);
    expect(restored.state.reduceMotion, isTrue);
    await restored.close();
  });

  testWidgets('reduce motion respects local setting without financial commands', (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester, fixture);
    router.go('/profile');
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('local-reduce-motion'));
    await revealProfile(tester, toggle);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(MediaQuery.of(tester.element(toggle)).disableAnimations, isTrue);
    expect(fixture.profilePatches, isEmpty);
    expect(fixture.postedKeys, isEmpty);
  });

}
