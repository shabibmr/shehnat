import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/features/profile/presentation/profile_identity_facts.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;
import 'profile_widget_test.dart' show revealProfile;

void main() {
  testWidgets('local identity privacy hides values without profile mutation',
      (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester, fixture);
    router.go('/profile');
    await tester.pumpAndSettle();
    final toggle = find.byKey(const Key('profile-identity-privacy'));
    await revealProfile(tester, toggle);
    expect(find.byType(ProfileIdentityFacts), findsOneWidget);
    expect(find.text('Nationality: India'), findsOneWidget);
    expect(find.text('Country of residence: United Arab Emirates'), findsOneWidget);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Identity details hidden in this view.'), findsOneWidget);
    expect(find.text('Nationality: India'), findsNothing);
    expect(find.text('Country of residence: United Arab Emirates'), findsNothing);
    expect(fixture.profilePatches, isEmpty);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(find.text('Nationality: India'), findsOneWidget);
    expect(fixture.profilePatches, isEmpty);
  });
}
