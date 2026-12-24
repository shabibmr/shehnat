import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/l10n/investor_strings.dart';
import 'package:shehnat_investor/screens/shell.dart';
import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

void main() {
  const names = ['Home', 'Shipments', 'Portfolio', 'Wallet', 'Profile'];

  test('localized navigation is distinct from canonical routes', () {
    const copy = InvestorStrings();
    expect([copy.home, copy.shipments, copy.portfolio, copy.wallet, copy.profile], names);
    expect(copy.shipments, 'Shipments');
    expect(copy.portfolio, 'Portfolio');
    expect(copy.profile, 'Profile');
  });

  testWidgets('five destinations stay reachable and current caption visible across viewport changes', (tester) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final handle = tester.ensureSemantics();
    var selected = 2;
    final bodyKey = GlobalKey();
    for (final size in [const Size(320,700), const Size(768,900), const Size(1024,768), const Size(1440,900)]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(MaterialApp(
        theme: investorTheme(),
        localizationsDelegates: const [InvestorStrings.delegate],
        home: StatefulBuilder(builder: (context,setState) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: Directionality(textDirection: TextDirection.rtl,
            child: AdaptiveInvestorShell(
              labels: names, selectedIndex: selected,
              onSelected: (i) => setState(() => selected = i),
              body: SizedBox(key: bodyKey),
            ),
          ),
        )),
      ));
      await tester.pumpAndSettle();
      final wide = size.width >= 840;
      expect(find.byType(NavigationRail), wide ? findsOneWidget : findsNothing);
      expect(find.byType(NavigationBar), wide ? findsNothing : findsOneWidget);
      expect(find.byKey(const Key('rail-current-destination')), wide ? findsOneWidget : findsNothing);
      expect(find.byKey(const Key('compact-current-destination')), wide ? findsNothing : findsOneWidget);
      final control = wide
          ? tester.widget<NavigationRail>(find.byType(NavigationRail)).onDestinationSelected!
          : tester.widget<NavigationBar>(find.byType(NavigationBar)).onDestinationSelected!;
      for (var i=0;i<names.length;i++) {
        control(i);
        await tester.pumpAndSettle();
        expect(selected,i);
        final caption = tester.widget<Text>(find.byKey(Key(wide ? 'rail-current-destination' : 'compact-current-destination')));
        expect(caption.data,names[i]);
        expect(tester.takeException(),isNull);
      }
      expect(find.byKey(bodyKey), findsOneWidget);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    }
    handle.dispose();
  });

  testWidgets('bottom navigation keyboard traversal activates a destination', (tester) async {
    tester.view.devicePixelRatio=1;
    tester.view.physicalSize=const Size(390,844);
    addTearDown(tester.view.reset);
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      theme: investorTheme(), localizationsDelegates: const [InvestorStrings.delegate],
      home: StatefulBuilder(builder:(context,setState)=>AdaptiveInvestorShell(
        labels: names, selectedIndex:selected,
        onSelected:(i)=>setState(()=>selected=i),
        body:const SizedBox.shrink(),
      )),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar),findsOneWidget);
    final destination=tester.element(find.byKey(const Key('investor-compact-keyboard')));
    bool focused(){
      final active=FocusManager.instance.primaryFocus?.context;
      if(active==null)return false;
      if(identical(active,destination))return true;
      var found=false;
      active.visitAncestorElements((element){
        if(identical(element,destination)){found=true;return false;}
        return true;
      });
      return found;
    }
    for(var step=0;step<16&&!focused();step++){
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
    }
    expect(focused(),isTrue,reason:'Bottom navigation must be reachable by Tab');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(selected,1);
    expect(tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex,1);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.pumpAndSettle();
    expect(selected,4);
    await tester.sendKeyEvent(LogicalKeyboardKey.home);
    await tester.pumpAndSettle();
    expect(selected,0);
  });

  testWidgets('wide rail supports keyboard selection without touching the body', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1200, 800);
    addTearDown(tester.view.reset);
    var selected = 0;
    await tester.pumpWidget(MaterialApp(
      theme: investorTheme(),
      localizationsDelegates: const [InvestorStrings.delegate],
      home: StatefulBuilder(builder: (context, setState) => AdaptiveInvestorShell(
        selectedIndex: selected, labels: names,
        onSelected: (i) => setState(() => selected = i),
        body: const SizedBox.shrink(),
      )),
    ));
    await tester.pumpAndSettle();
    final focus = tester.widget<Focus>(find.byKey(const Key('investor-rail-keyboard')));
    final node = FocusNode();
    addTearDown(node.dispose);
    // Exercise the actual registered handler at the rail boundary.
    expect(focus.onKeyEvent!(node, const KeyDownEvent(
      physicalKey: PhysicalKeyboardKey.arrowDown,
      logicalKey: LogicalKeyboardKey.arrowDown,
      timeStamp: Duration.zero,
    )), KeyEventResult.handled);
    await tester.pumpAndSettle();
    expect(selected, 1);
  });

  testWidgets('switching shell branches preserves the original holding version and portfolio filters', (tester) async {
    final fixture = InvestorFixture();
    final router = await start(tester,fixture);
    const path = '/portfolio/$fixtureListingId?versionId=version-1';
    router.go(path);
    await tester.pumpAndSettle();
    Future<void> select(int i) async {
      await tester.tap(find.byKey(ValueKey('investor-destination-$i')));
      await tester.pumpAndSettle();
    }
    await select(0);
    expect(router.routeInformationProvider.value.uri.path,'/home');
    await select(2);
    expect(router.routeInformationProvider.value.uri.toString(),path);
    router.go('/portfolio?group=completed&statement=posted');
    await tester.pumpAndSettle();
    await select(3);
    expect(router.routeInformationProvider.value.uri.path,'/wallet');
    await select(2);
    expect(router.routeInformationProvider.value.uri.queryParameters['group'],'completed');
    expect(router.routeInformationProvider.value.uri.queryParameters['statement'],'posted');
    expect(fixture.postedKeys,isEmpty);
  });
}
