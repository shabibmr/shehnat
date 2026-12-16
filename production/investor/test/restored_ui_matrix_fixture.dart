import 'dart:ui';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/demo/demo_backend.dart';
import 'package:shehnat_investor/demo/demo_controls.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_stores.dart';
import 'package:shehnat_investor/theme/shehnat_theme.dart';
import 'package:shehnat_investor/widgets/investor_layout.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

const restoredMatrixBoundary = ValueKey('restored-route-matrix');

/// Ignore partially clipped text in the pixel-based contrast check; it would
/// otherwise sample an adjacent border, not the actual glyph foreground.
class _VisibleContrast extends MinimumTextContrastGuideline {
  const _VisibleContrast();

  @override
  bool isNodeOffScreen(Rect paintBounds, FlutterView window) =>
      paintBounds.top < -4 || paintBounds.left < -4 ||
      paintBounds.bottom > window.physicalSize.height + 4 ||
      paintBounds.right > window.physicalSize.width + 4;
}

/// Actual Investor route widgets over a deterministic local backend. Theme
/// and direction overrides exist only in this test harness; they do not
/// advertise new production locales or change authentication or commands.
Future<void> exerciseRestoredRoutes(
  WidgetTester tester, {
  required Size size,
  required bool mint,
  required TextDirection direction,
  required double scale,
  bool checkGuidelines = true,
  Future<void> Function(String name)? capture,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  FlutterSecureStorage.setMockInitialValues({});
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final now = DateTime.utc(2027, 1, 10, 9);
  final engine = DemoEngine.fresh(now);
  final holding = engine.deals.first;
  final heldId = holding['id'] as String;
  engine.contribute(heldId, holding['minimum'] as int, 'matrix-seed');
  final listingId = engine.deals.last['id'] as String;
  final backend = DemoBackend(() => engine, clock: () => now);
  final theme = investorTheme(mint: mint);
  final semantics = tester.ensureSemantics();
  try {
    await tester.pumpWidget(RepaintBoundary(
      key: restoredMatrixBoundary,
      child: ShehnatInvestorApp(
        sessionRepository: const DemoSessionRepository(),
        pendingStore: DemoPendingStore(prefs),
        withdrawalStore: DemoWithdrawalStore(prefs),
        pickFile: demoPickFile,
        createClient: (token) => ApiClient(baseUrl: 'https://demo.invalid',
          token: token, httpClient: backend),
        demo: DemoControls(exit: () async {}, reset: () async {}),
        builder: (context, child) => Theme(
          data: theme,
          child: Directionality(textDirection: direction,
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            )),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(Scaffold).last));
    final routes = <String, String>{
      'home': '/home',
      'shipments': '/shipments',
      'shipment-detail': '/shipments/$listingId',
      'participation': '/shipments/$listingId/invest',
      'portfolio': '/portfolio',
      'holding': '/portfolio/$heldId',
      'wallet': '/wallet',
      'top-up': '/wallet/add',
      'withdrawal': '/wallet/withdraw',
      'profile': '/profile',
      'bank-accounts': '/profile/bank-accounts',
      'documents': '/profile/documents',
      'notifications': '/profile/notifications',
      'kyc-status': '/kyc/status',
      'kyc': '/kyc',
      'equity': '/profile/equity',
      'capital': '/profile/equity/capital',
      'treasury': '/profile/equity/treasury',
    };

    Future<void> checkViewport(String reason) async {
      expect(tester.takeException(), isNull, reason: reason);
      if (checkGuidelines) {
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline), reason: reason);
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline), reason: reason);
        await expectLater(tester, meetsGuideline(const _VisibleContrast()), reason: reason);
      }
    }

    for (final route in routes.entries) {
      final reason = '${route.value} · $size · mint=$mint · $direction · x$scale';
      router.go(route.value);
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, route.value, reason: reason);
      final content = find.byType(InvestorContent).last;
      expect(content, findsOneWidget, reason: reason);
      final context = tester.element(content);
      expect(Directionality.of(context), direction, reason: reason);
      expect(ShehnatTokens.of(context).surface,
        mint ? ShehnatTokens.mint.surface : ShehnatTokens.light.surface, reason: reason);
      expect(MediaQuery.textScalerOf(context).scale(16), 16 * scale, reason: reason);
      final scrollable = find.descendant(of: content, matching: find.byType(Scrollable)).first;
      final position = tester.state<ScrollableState>(scrollable).position;
      expect(position.hasContentDimensions, isTrue, reason: reason);
      expect(position.axis, Axis.vertical, reason: reason);
      position.jumpTo(position.minScrollExtent);
      await tester.pumpAndSettle();
      await checkViewport('$reason top');
      if (capture != null) await capture('${route.key}-top');
      var steps = 0;
      while (position.pixels < position.maxScrollExtent - .5) {
        final previous = position.pixels;
        position.jumpTo((previous + position.viewportDimension * .8)
          .clamp(position.minScrollExtent, position.maxScrollExtent).toDouble());
        await tester.pumpAndSettle();
        expect(position.pixels, greaterThan(previous), reason: reason);
        expect(tester.takeException(), isNull, reason: '$reason scroll $steps');
        expect(++steps, lessThanOrEqualTo(120), reason: 'bounded scroll: $reason');
      }
      expect(position.pixels, closeTo(position.maxScrollExtent, .5), reason: reason);
      if (steps > 0) {
        await checkViewport('$reason bottom');
        if (capture != null) await capture('${route.key}-bottom');
      }
      position.jumpTo(position.minScrollExtent);
      await tester.pumpAndSettle();
    }
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    expect(await const FlutterSecureStorage().readAll(), isEmpty);
  } finally {
    semantics.dispose();
  }
}
