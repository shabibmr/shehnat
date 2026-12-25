import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/keyboard_focus.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'participation_fixtures.dart';
import 'participation_test.dart' show start;

/// Browser walkthrough faults 1 to 5 (IR-16.06): the control with keyboard
/// focus is always on screen with a ring that can be seen, Tab goes in order,
/// survives a control disappearing and can leave the app.
const _routes = [
  '/home',
  '/shipments',
  '/shipments/$fixtureListingId',
  '/portfolio',
  '/wallet',
  '/profile',
];

Finder get _frame => find.byType(KeyboardFocusFrame);

/// The part of the focused control that its scroll areas leave showing.
Rect _showing(FocusNode node) {
  var rect = node.rect;
  node.context!.visitAncestorElements((element) {
    if (element.widget is Viewport) {
      final box = element.renderObject! as RenderBox;
      rect = rect.intersect(box.localToGlobal(Offset.zero) & box.size);
    }
    return true;
  });
  return rect;
}

/// Matches a 2 px stroke in [color], at [at] when given, wherever it is drawn.
PaintPattern _ring(Color color, [Rect? at]) => paints
  ..something((method, arguments) {
    if (method != #drawRRect) return false;
    final paint = arguments[1] as Paint;
    return paint.style == PaintingStyle.stroke &&
        paint.strokeWidth == 2 &&
        paint.color.toARGB32() == color.toARGB32() &&
        (at == null || (arguments[0] as RRect).outerRect == at);
  });

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

void main() {
  for (final size in [const Size(390, 844), const Size(1440, 900)]) {
    for (final route in _routes) {
      testWidgets('$route · ${size.width.toInt()}: focus stays on screen', (
        tester,
      ) async {
        FlutterSecureStorage.setMockInitialValues({});
        final router = await start(
          tester,
          InvestorFixture(invested: !route.startsWith('/shipments/')),
        );
        tester.view.physicalSize = size;
        router.go(route);
        await tester.pumpAndSettle();

        final hidden = <String>{};
        Future<void> press({required bool back}) async {
          if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.tab);
          if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.pumpAndSettle();
          final node = FocusManager.instance.primaryFocus!;
          final showing = _showing(node);
          final wanted = math.min(node.rect.height, 44);
          if (showing.width <= 0 || showing.height < wanted - .5) {
            hidden.add('${back ? 'Shift+Tab' : 'Tab'} ${node.rect}');
          }
        }

        // Far enough to pass the last control and start again at the top.
        for (var i = 0; i < 60; i++) {
          await press(back: false);
        }
        for (var i = 0; i < 60; i++) {
          await press(back: true);
        }
        expect(hidden, isEmpty);
      });
    }
  }

  Future<bool> tab(WidgetTester tester, {bool back = false}) async {
    if (back) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    if (back) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pumpAndSettle();
    return handled;
  }

  /// Whether [finder] is the focused control: inside it, or wrapped round it.
  bool focused(Finder finder) {
    final node = FocusManager.instance.primaryFocus;
    final context = node?.context;
    // A scope holds everything, and means no control has focus.
    if (node is FocusScopeNode || context is! Element) return false;
    final wanted = finder.evaluate().toSet();
    var found = false;
    void walk(Element e) {
      if (wanted.contains(e)) found = true;
      if (!found) e.visitChildren(walk);
    }

    walk(context);
    context.visitAncestorElements((e) {
      if (wanted.contains(e) && e.widget is ShehnatButton) found = true;
      return !found;
    });
    return found;
  }

  Future<void> tabTo(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 60 && !focused(finder); i++) {
      await tab(tester);
    }
    expect(focused(finder), isTrue, reason: '$finder');
  }

  Future<void> open(WidgetTester tester, String route) async {
    FlutterSecureStorage.setMockInitialValues({});
    final router = await start(
          tester,
          InvestorFixture(invested: !route.startsWith('/shipments/')),
        );
    tester.view.physicalSize = const Size(390, 844);
    router.go(route);
    await tester.pumpAndSettle();
  }

  testWidgets('pinned actions come once, after the page they are pinned to', (
    tester,
  ) async {
    await open(tester, '/shipments/$fixtureListingId');
    final pinned = find.widgetWithText(ShehnatButton, 'Invest');
    final menu = find.byType(NavigationBar);
    var visits = 0;
    // One trip round the page, ending where the bottom menu starts.
    for (var i = 0; i < 40; i++) {
      await tab(tester);
      if (focused(pinned)) visits++;
      final node = FocusManager.instance.primaryFocus!;
      if (node.rect.top >= tester.getRect(menu).top) break;
    }
    expect(visits, 1);
  });

  testWidgets('choosing a portfolio filter keeps focus on it', (tester) async {
    await open(tester, '/portfolio');
    final chip = find.text('Completed');
    await tabTo(tester, chip);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(focused(chip), isTrue);
  });

  testWidgets('a step that replaces its button carries on from there', (
    tester,
  ) async {
    await open(tester, '/shipments/$fixtureListingId/invest');
    await tester.enterText(find.byType(TextField).first, '50');
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    final review = find.text('Review investment');
    await tabTo(tester, review);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(review, findsNothing);
    // Nothing is focused, so a second Enter cannot confirm anything.
    expect(FocusManager.instance.primaryFocus, isA<FocusScopeNode>());

    await tab(tester);
    final node = FocusManager.instance.primaryFocus!;
    expect(node, isNot(isA<FocusScopeNode>()));
    expect(node.rect.top, greaterThan(100), reason: 'not the top bar');
    expect(node.rect.bottom, lessThan(760), reason: 'not the bottom menu');
  });

  testWidgets('a removed control hands on to its neighbours, not the top', (
    tester,
  ) async {
    final rows = ValueNotifier([1, 2, 3, 4]);
    addTearDown(rows.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: investorTheme(),
        builder: (_, child) => KeyboardFocusFrame(child: child!),
        home: Scaffold(
          body: ValueListenableBuilder(
            valueListenable: rows,
            builder: (_, value, _) => Column(
              children: [
                for (final i in value)
                  TextButton(
                    key: ValueKey(i),
                    onPressed: () {},
                    child: Text('Row $i'),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    await tabTo(tester, find.text('Row 1'));
    await tabTo(tester, find.text('Row 3'));
    rows.value = [1, 2, 4];
    await tester.pumpAndSettle();
    await tab(tester);
    expect(focused(find.text('Row 4')), isTrue);

    rows.value = [1, 2];
    await tester.pumpAndSettle();
    await tab(tester, back: true);
    expect(focused(find.text('Row 2')), isTrue);
  });

  // The menu comes last on a phone and first on a wide screen.
  for (final (route, size) in [
    ('/home', const Size(390, 844)),
    ('/home', const Size(1440, 900)),
    ('/kyc', const Size(390, 844)),
  ]) {
    testWidgets('$route · ${size.width.toInt()} on the web: Tab can leave', (
      tester,
    ) async {
      KeyboardFocusFrame.debugLeaveAtEdge = true;
      addTearDown(() => KeyboardFocusFrame.debugLeaveAtEdge = null);
      await open(tester, route);
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();

      for (final back in [false, true]) {
        var left = 0;
        for (var i = 0; i < 60 && left == 0; i++) {
          if (!await tab(tester, back: back)) left++;
        }
        expect(left, 1, reason: back ? 'Shift+Tab' : 'Tab');
        // Coming back in lands on a control again.
        expect(await tab(tester, back: back), isTrue);
        expect(
          FocusManager.instance.primaryFocus,
          isNot(isA<FocusScopeNode>()),
        );
      }
    });
  }

  testWidgets('a dialog keeps Tab inside on the web', (tester) async {
    KeyboardFocusFrame.debugLeaveAtEdge = true;
    addTearDown(() => KeyboardFocusFrame.debugLeaveAtEdge = null);
    await tester.pumpWidget(
      MaterialApp(
        theme: investorTheme(),
        builder: (_, child) => KeyboardFocusFrame(child: child!),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => AlertDialog(
                  actions: [
                    TextButton(onPressed: () {}, child: const Text('No')),
                    TextButton(onPressed: () {}, child: const Text('Yes')),
                  ],
                ),
              ),
              child: const Text('Ask'),
            ),
          ),
        ),
      ),
    );
    await tabTo(tester, find.text('Ask'));
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    for (var i = 0; i < 8; i++) {
      expect(await tab(tester), isTrue);
      expect(focused(find.text('No')) || focused(find.text('Yes')), isTrue);
    }
  });

  testWidgets('every kind of control gets the ring, and only from the keyboard', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: investorTheme(),
        builder: (_, child) => KeyboardFocusFrame(child: child!),
        home: Scaffold(
          body: Column(
            children: [
              ShehnatButton(label: 'Invest', onPressed: () {}),
              IconButton(onPressed: () {}, icon: const Icon(Icons.refresh)),
              TextButton(onPressed: () {}, child: const Text('Text')),
              ChoiceChip(
                label: const Text('Chip'),
                selected: true,
                onSelected: (_) {},
              ),
              ListTile(title: const Text('Row'), onTap: () {}),
              InkWell(onTap: () {}, child: const Text('Card')),
            ],
          ),
        ),
      ),
    );
    final tokens = ShehnatTokens.of(tester.element(find.text('Row')));
    expect(_frame, isNot(_ring(tokens.focusRing)));

    for (var i = 0; i < 6; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      final ring = FocusManager.instance.primaryFocus!.rect
          .inflate(4)
          .intersect(tester.getRect(_frame));
      expect(
        _frame,
        _ring(tokens.surface, ring.deflate(3)),
        reason: 'control $i',
      );
      expect(
        _frame,
        _ring(tokens.focusRing, ring.deflate(1)),
        reason: 'control $i',
      );
    }

    // Touch puts the ring away.
    await tester.tap(find.text('Chip'));
    await tester.pumpAndSettle();
    expect(_frame, isNot(_ring(tokens.focusRing)));
  });

  testWidgets('the ring follows its control and hides once scrolled away', (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: investorTheme(),
        builder: (_, child) => KeyboardFocusFrame(child: child!),
        home: Scaffold(
          appBar: AppBar(),
          body: SingleChildScrollView(
            controller: scroll,
            child: Column(
              children: [
                const SizedBox(width: double.infinity, height: 200),
                TextButton(onPressed: () {}, child: const Text('Only')),
                const SizedBox(height: 2000),
              ],
            ),
          ),
        ),
      ),
    );
    final tokens = ShehnatTokens.of(tester.element(find.text('Only')));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    scroll.jumpTo(60);
    await tester.pumpAndSettle();
    final ring = FocusManager.instance.primaryFocus!.rect.inflate(4);
    expect(_frame, _ring(tokens.focusRing, ring.deflate(1)));
    scroll.jumpTo(900);
    await tester.pumpAndSettle();
    expect(_frame, isNot(_ring(tokens.focusRing)));
  });

  for (final mint in [false, true]) {
    test('one ring colour stands out on every background · mint $mint', () {
      final t = investorTheme(mint: mint).extension<ShehnatTokens>()!;
      for (final background in [
        t.bg,
        t.surface,
        t.surfaceSubtle,
        t.primary,
        t.primaryHover,
        t.signatureBg,
        t.signatureAccent,
        t.statusNegative,
      ]) {
        expect(
          math.max(
            _contrast(t.surface, background),
            _contrast(t.focusRing, background),
          ),
          greaterThanOrEqualTo(3),
          reason: '$background',
        );
      }
    });
  }
}
