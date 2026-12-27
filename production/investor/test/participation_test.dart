import 'package:shehnat_investor/features/portfolio/presentation/posted_allocation_figures.dart';
import 'package:shehnat_investor/features/portfolio/presentation/payout_figures.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_ui/shehnat_ui.dart';

import 'information_assertions.dart';

import 'package:go_router/go_router.dart';
import 'package:shehnat_investor/app.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/features/investor_data/presentation/financial_scope.dart';
import 'package:shehnat_investor/features/investor_data/presentation/bloc/read_event.dart';

import 'participation_fixtures.dart';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_bloc.dart';
import 'package:shehnat_investor/features/access/presentation/bloc/access_event.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_bloc.dart';
import 'package:shehnat_investor/features/authentication/presentation/bloc/auth_event.dart';

bool _captureFontsLoaded = false;

Future<GoRouter> start(WidgetTester tester, InvestorFixture fixture) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  if (const String.fromEnvironment('CAPTURE_DIR').isNotEmpty &&
      !_captureFontsLoaded) {
    for (final item in [('Inter', 'Inter.ttf'), ('Manrope', 'Manrope.ttf')]) {
      await (FontLoader('packages/shehnat_ui/${item.$1}')..addFont(
            rootBundle.load('packages/shehnat_ui/assets/fonts/${item.$2}'),
          ))
          .load();
    }
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    _captureFontsLoaded = true;
  }
  await tester.pumpWidget(
    RepaintBoundary(
      key: const ValueKey('participation-capture'),
      child: ShehnatInvestorApp(
        sessionRepository: FixtureSessionRepository(
          initialCredential: 'fixture',
        ),
        createClient: (_) => fixture.client(),
        pendingStore: fixture.store,
      ),
    ),
  );
  await tester.pumpAndSettle();
  return GoRouter.of(tester.element(find.byType(NavigationBar)));
}

Future<void> capture(WidgetTester tester, String name) async {
  const directory = String.fromEnvironment('CAPTURE_DIR');
  if (directory.isEmpty) {
    return;
  }
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('participation-capture')),
  );
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 2);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$directory/$name.png');
    await file.parent.create(recursive: true);
    await file.writeAsBytes(data!.buffer.asUint8List());
    image.dispose();
  });
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  for (var i = 0; i < 20 && target.hitTestable().evaluate().isEmpty; i++) {
    await tester.drag(find.byType(ListView).last, const Offset(0, -350));
    await tester.pumpAndSettle();
  }
  expect(target.hitTestable(), findsOneWidget);
}

Future<void> click(WidgetTester tester, String text) async {
  final target = find.text(text);
  await reveal(tester, target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> openCard(WidgetTester tester) async {
  final card = find.byKey(const ValueKey('home-listing-$fixtureListingId'));
  await reveal(tester, card);
  await tester.tap(card);
  await tester.pumpAndSettle();
}

Future<void> review(WidgetTester tester, GoRouter router) async {
  router.go('/shipments/$fixtureListingId/invest');
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField), '50.00');
  await click(tester, 'Review investment');
  await reveal(tester, find.byType(Checkbox));
  await tester.tap(find.byType(Checkbox));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets(
    'opportunity calculator amount prefills existing contribution review',
    (tester) async {
      final fixture = InvestorFixture();
      final router = await start(tester, fixture);
      router.go('/shipments/$fixtureListingId');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('opportunity-tab-calculator')));
      await tester.pumpAndSettle();
      final input = find.byKey(const Key('calculator-amount'));
      await reveal(tester, input);
      await tester.enterText(input, '50.25');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('calculator-roi')), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      await click(tester, 'Invest');
      final amount = find.byType(TextFormField);
      expect(tester.widget<TextFormField>(amount).controller?.text, '50.25');
      expect(find.text('Review investment'), findsOneWidget);
      expect(find.byType(Checkbox), findsNothing);
    },
  );

  testWidgets(
    'dashboard shortcuts open the requested portfolio listing group',
    (tester) async {
      final fixture = InvestorFixture()
        ..portfolioSummary = {
          'contributedCents': '5000',
          'refundedCents': '0',
          'holdingCount': '1',
          'statusCounts': {'live': '1', 'completed': '0', 'other': '0'},
        };
      final router = await start(tester, fixture);
      router.go('/portfolio?group=completed');
      await tester.pumpAndSettle();
      expect(router.routeInformationProvider.value.uri.path, '/portfolio');
      expect(
        router.routeInformationProvider.value.uri.queryParameters['group'],
        'completed',
      );
      expect(
        find.text('No matching holdings in the loaded records.'),
        findsOneWidget,
      );
      expect(
        tester.widget<ShehnatEmptyState>(find.byType(ShehnatEmptyState)).illustration,
        ShehnatArt.shipment,
      );
      expect(holdingRows(), findsNothing);
      expect(find.text('Net invested'), findsOneWidget);
      await click(tester, 'On-going');
      expect(
        router.routeInformationProvider.value.uri.queryParameters['group'],
        isNull,
      );
      expect(holdingRows(), findsOneWidget);
      expect(fixture.postedKeys, isEmpty);
      router.go('/home');
      await tester.pumpAndSettle();
      await click(tester, 'Show all');
      router.go('/portfolio?group=completed');
      await tester.pumpAndSettle();
      expect(
        router.routeInformationProvider.value.uri.queryParameters['group'],
        'completed',
      );
      expect(
        router.routeInformationProvider.value.uri.queryParameters['statement'],
        isNull,
      );
      router.go('/home');
      await tester.pumpAndSettle();
      // With nothing settled, Home has no settlement row to open.
      expect(find.byTooltip('View posted settlements'), findsNothing);
      router.go('/portfolio?statement=posted');
      await tester.pumpAndSettle();
      final posted = router.routeInformationProvider.value.uri;
      expect(posted.path, '/portfolio');
      expect(posted.queryParameters['statement'], 'posted');
      expect(find.text('No posted settlements'), findsOneWidget);
      expect(find.byType(PayoutFigures), findsNothing);
    },
  );

  testWidgets(
    'version-pinned holding displays collection separately from closure and settlement',
    (tester) async {
      final f = InvestorFixture()
        ..progressScheduleFields = {
          'shipments': [
            {
              'number': 1,
              'name': 'Collection shipment',
              'plannedStartDays': 0,
              'stage': 5,
              'milestones': [
                {'stage': 2, 'recordedAt': '2026-12-01T00:00:00Z'},
              ],
              'collection': {
                'collectionStatus': 'fully_paid',
                'collectionClosed': false,
                'expectedSaleCents': '9007199254740993',
                'invoiceAmountCents': '9007199254740993',
                'receivedCents': '9007199254740993',
                'approvedShortfallCents': '0',
                'outstandingCents': '0',
              },
            },
          ],
        };
      final router = await start(tester, f);
      router.go('/portfolio/$fixtureListingId?versionId=version-1');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('holding-tab-tracking')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Collection status · Fully paid'));
      expect(find.text('Collection closed · No'), findsOneWidget);
      expectMetric(
        tester,
        'Recorded shipment receipts',
        r'$90,071,992,547,409.93',
        count: 1,
      );
      expect(
        find.text(
          'Shipment-wide collection only; this is not your settlement or personal return.',
        ),
        findsNothing,
      );
      expect(find.text('Recorded milestones'), findsOneWidget);
      expect(
        find.text('Loaded\n${shown(tester, '2026-12-01T00:00:00Z')}'),
        findsOneWidget,
      );
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets(
    'written off and historical collection shapes do not fabricate amounts',
    (tester) async {
      final f = InvestorFixture()
        ..progressScheduleFields = {
          'shipments': [
            {
              'number': 1,
              'name': 'Written-off shipment',
              'plannedStartDays': 0,
              'stage': 5,
              'milestones': [],
              'collection': {
                'collectionStatus': 'written_off',
                'collectionClosed': true,
                'receivedCents': '0',
              },
            },
            {
              'number': 2,
              'name': 'Historical shipment',
              'plannedStartDays': 1,
              'stage': 1,
              'milestones': [],
            },
          ],
        };
      final router = await start(tester, f);
      router.go('/portfolio/$fixtureListingId?versionId=version-1');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('holding-tab-tracking')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Collection status · Written off'));
      expect(find.text('Collection closed · Yes'), findsOneWidget);
      expectMetric(tester, 'Recorded shipment receipts', r'$0.00', count: 1);
      expect(find.textContaining('Confirmed shipment invoice'), findsNothing);
      expect(
        find.textContaining('Outstanding shipment collection'),
        findsNothing,
      );
      expect(find.text('Recorded milestones'), findsNWidgets(2));
      expect(
        find.text('No milestones recorded for this shipment.'),
        findsNWidgets(2),
      );
      await reveal(tester, find.text('Collection information unavailable.'));
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets(
    'holding progress displays authorized revised cycle and server delay',
    (tester) async {
      final f = InvestorFixture()
        ..progressScheduleFields = {
          'originalCycleDays': 30,
          'effectiveCycleDays': 45,
          'schedule': {
            'originalCycleDays': 30,
            'effectiveCycleDays': 45,
            'fundedAt': '2026-10-01T00:00:00Z',
            'revisedExpectedAt': '2026-11-15T00:00:00Z',
            'late': true,
          },
        };
      final router = await start(tester, f);
      router.go('/portfolio/$fixtureListingId?versionId=version-1');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('holding-tab-tracking')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Shipment schedule'));
      expect(find.text('Original planned cycle · 30 days'), findsOneWidget);
      expect(find.text('Effective planned cycle · 45 days'), findsOneWidget);
      expect(find.text('The shipment schedule was updated.'), findsOneWidget);
      expect(
        find.text(
          'Revised expected shipment completion · ${formatDateText('2026-11-15T00:00:00Z')}',
        ),
        findsOneWidget,
      );
      expect(find.text('The shipment is overdue.'), findsOneWidget);
      expect(
        find.text(
          'This is an operational shipment estimate, not a settlement or payment date.',
        ),
        findsNothing,
      );
    },
  );

  testWidgets(
    'historical holding without schedule shows only available cycles',
    (tester) async {
      final f = InvestorFixture()
        ..progressScheduleFields = {
          'originalCycleDays': 30,
          'effectiveCycleDays': 45,
          'schedule': null,
        };
      final router = await start(tester, f);
      router.go('/portfolio/$fixtureListingId?versionId=version-1');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('holding-tab-tracking')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Shipment schedule'));
      expect(find.text('Original planned cycle · 30 days'), findsOneWidget);
      expect(find.text('The shipment schedule was updated.'), findsOneWidget);
      expect(
        find.text('Funding-based schedule unavailable for this revision.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Revised expected shipment completion'),
        findsNothing,
      );
      expect(find.textContaining('shipment schedule is overdue'), findsNothing);
    },
  );

  testWidgets('unchanged cycle does not claim an approved schedule change', (
    tester,
  ) async {
    final f = InvestorFixture()
      ..progressScheduleFields = {
        'originalCycleDays': 45,
        'effectiveCycleDays': 45,
        'schedule': {
          'originalCycleDays': 45,
          'effectiveCycleDays': 45,
          'fundedAt': '2026-10-01T00:00:00Z',
          'revisedExpectedAt': '2026-11-15T00:00:00Z',
          'late': false,
        },
      };
    final router = await start(tester, f);
    router.go('/portfolio/$fixtureListingId?versionId=version-1');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('holding-tab-tracking')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Shipment schedule'));
    expect(find.text('The shipment schedule was updated.'), findsNothing);
    expect(find.textContaining('shipment schedule is overdue'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });

  testWidgets(
    'actual portfolio and wallet routes page, retry and render posted records',
    (tester) async {
      final f = InvestorFixture()..statementJourney = true;
      final router = await start(tester, f);
      router.go('/portfolio');
      await tester.pumpAndSettle();
      await click(tester, 'Load more');
      expect(f.portfolioQueries.any((q) => q['offset'] == '1'), isTrue);
      await reveal(tester, find.text('Second shipment'));
      router.go('/portfolio?statement=posted');
      await tester.pumpAndSettle();
      await reveal(tester, find.byType(PostedAllocationFigures));
      expect(
        find.descendant(
          of: find.byType(PostedAllocationFigures),
          matching: find.textContaining(r'Loss $1.01'),
        ),
        findsOneWidget,
      );
      router.go('/portfolio/$fixtureListingId');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('holding-tab-tracking')));
      await tester.pumpAndSettle();
      await reveal(tester, find.text('Shipment progress'));
      router.go('/wallet');
      await tester.pumpAndSettle();
      f.failStatementPage = true;
      await click(tester, 'Load older transactions');
      expect(find.text('Unable to load older records'), findsOneWidget);
      f.failStatementPage = false;
      await click(tester, 'Retry loading older transactions');
      expect(
        f.statementQueries.any(
          (q) => q['before'] == '00000000-0000-4000-8000-000000000003',
        ),
        isTrue,
      );
      expect(find.text('Synthetic credit'), findsOneWidget);
      final filter = find.byKey(const Key('wallet-direction-filter'));
      // Return to the top of the wallet statement before selecting the filter.
      for (
        var i = 0;
        i < 10 &&
            find.text('Filters').hitTestable().evaluate().isEmpty;
        i++
      ) {
        await tester.drag(find.byType(ListView).last, const Offset(0, 350));
        await tester.pumpAndSettle();
      }
      await click(tester, 'Filters');
      await tester.ensureVisible(filter);
      await tester.tap(filter);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Credits').last);
      await tester.pumpAndSettle();
      expect(f.statementQueries.last['direction'], 'credit');
      expect(f.statementQueries.last.containsKey('before'), isFalse);
      expect(find.text('listing investor funding'), findsNothing);
      expect(f.postedKeys, isEmpty);
    },
  );

  testWidgets(
    'changed approved terms disable previously acknowledged confirmation',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      await review(tester, router);
      final scope = tester
          .element(find.byType(Checkbox))
          .read<FinancialScope>();
      f.approvedVersion = 'version-2';
      scope.participation(fixtureListingId).add(const ReadRequested());
      await tester.pumpAndSettle();
      expect(find.text('Approved terms changed'), findsOneWidget);
      expect(
        tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isFalse,
      );
      await reveal(tester, find.text('Confirm investment'));
      await tester.tap(find.text('Confirm investment'));
      await tester.pumpAndSettle();
      expect(f.postedKeys, isEmpty);
      expect(f.store.entries, isEmpty);
    },
  );
  test('USD entry remains exact and rejects invalid representations', () {
    expect(centsFromUsd('50.01'), '5001');
    expect(centsFromUsd('0.10'), '10');
    expect(centsFromUsd('99999999.99'), '9999999999');
    for (final input in [
      '0',
      '-1',
      '1.001',
      '1e3',
      'NaN',
      '1,000.00',
      '00.50',
    ]) {
      expect(() => centsFromUsd(input), throwsFormatException);
    }
    expect(validateContribution('500', '1000', '500', '1000'), isNull);
    expect(validateContribution('501', '1000', '1000', '1000'), isNotNull);
    expect(validateContribution('1001', '1000', '2000', '1000'), isNotNull);
  });
  testWidgets(
    'discover, review, confirm, then load the persisted holding and wallet',
    (tester) async {
      final f = InvestorFixture(invested: false);
      final container = await start(tester, f);
      await capture(tester, "overview");
      container.go('/shipments');
      await tester.pumpAndSettle();
      await openCard(tester);
      await capture(tester, 'opportunity');
      await click(tester, 'Invest');
      await tester.enterText(find.byType(TextFormField), '50.00');
      await click(tester, 'Review investment');
      expect(f.postedKeys, isEmpty); // Reviewing is never a money command.
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await capture(tester, 'review');
      await click(tester, 'Confirm investment');
      await capture(tester, 'receipt');
      expect(find.text('Investment confirmed'), findsOneWidget);
      expect(f.writes, 1);
      expect(f.postedAmounts, ['5000']);
      expect(f.postedReviews.single, {
        'listingVersionId': 'version-1',
        'ruleCode': 'listing_settlement',
        'ruleRevision': 1,
        'riskAcknowledged': true,
      });
      expect(f.store.entries, isEmpty);
      await click(tester, 'View in Investments');
      expect(
        find.text('Contribution: contribution-1', findRichText: true),
        findsNothing,
      );
      container.go('/wallet');
      await tester.pumpAndSettle();
      expect(find.text(r'$950.00'), findsOneWidget);
    },
  );
  testWidgets('waived listing discloses treasury terms before participation', (
    tester,
  ) async {
    final f = InvestorFixture(shareholderWaived: true, invested: false);
    final router = await start(tester, f);
    router.go('/shipments');
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Shareholder Listing'));
    expect(find.text('Deposit waived'), findsOneWidget);
    await openCard(tester);
    await tester.tap(find.byKey(const Key('opportunity-tab-financials')));
    await tester.pumpAndSettle();
    await reveal(tester, find.text('Deal Broker deposit waived'));
    expect(find.text('Treasury stand-in · \$200.00'), findsOneWidget);
    expect(find.textContaining('Deal Broker deposit ·'), findsNothing);
    await reveal(
      tester,
      find.text(
        'Shareholder / Reserve split of treasury profit · 75.00% / 25.00%',
      ),
    );
    await click(tester, 'Invest');
    await tester.enterText(find.byType(TextFormField), '50.00');
    await click(tester, 'Review investment');
    await reveal(tester, find.text('Deal Broker deposit waived'));
    expect(f.postedKeys, isEmpty);
  });

  testWidgets(
    'execution gate permits review but never dispatches a contribution',
    (tester) async {
      final f = InvestorFixture(enabled: false);
      final c = await start(tester, f);
      await review(tester, c);
      expect(find.text('Investing is not available yet'), findsOneWidget);
      await reveal(tester, find.text('Confirm investment'));
      await tester.tap(find.text('Confirm investment'));
      await tester.pump();
      expect(f.postedKeys, isEmpty);
    },
  );
  testWidgets(
    'lost response survives navigation and retries the same amount and key',
    (tester) async {
      final f = InvestorFixture(failFirst: true);
      final c = await start(tester, f);
      await review(tester, c);
      await click(tester, 'Confirm investment');
      expect(find.text('Unconfirmed submission'), findsOneWidget);
      expect(f.store.entries.length, 1);
      final saved = f.postedKeys.single;
      c.go('/wallet');
      await tester.pumpAndSettle();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
      f.approvedVersion = 'version-2';
      final resumed = await start(tester, f);
      resumed.go('/shipments/$fixtureListingId/invest');
      await tester.pumpAndSettle();
      expect(find.byType(TextFormField), findsNothing);
      await reveal(
        tester,
        find.textContaining('Retrying sends your saved request'),
      );
      await reveal(tester, find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await click(tester, 'Retry same investment');
      expect(f.postedKeys, [saved, saved]);
      expect(f.writes, 1);
      expect(f.postedAmounts, ['5000', '5000']);
      expect(f.postedReviews.first, f.postedReviews.last);
      expect(
        find.text(
          'The existing investment was recovered. It was not posted again.',
        ),
        findsOneWidget,
      );
    },
  );
  testWidgets('server rejection never becomes a success receipt', (
    tester,
  ) async {
    final f = InvestorFixture(reject: true);
    final c = await start(tester, f);
    await review(tester, c);
    await click(tester, 'Confirm investment');
    expect(find.text('Investment confirmed'), findsNothing);
    expect(find.text('Not confirmed'), findsOneWidget);
    expect(f.store.entries, isEmpty);
  });
  testWidgets('unapproved investor cannot review or send a contribution', (
    tester,
  ) async {
    final f = InvestorFixture(verified: false);
    final c = await start(tester, f);
    c.go('/shipments/$fixtureListingId/invest');
    await tester.pumpAndSettle();
    expect(find.text('Verification required'), findsOneWidget);
    await click(tester, 'Review investment');
    expect(find.text('Review your investment'), findsNothing);
    expect(f.postedKeys, isEmpty);
  });
  testWidgets(
    'wallet command deep links redirect an unverified investor to status',
    (tester) async {
      final f = InvestorFixture(verified: false);
      final router = await start(tester, f);
      for (final path in ['/wallet/add', '/wallet/withdraw']) {
        router.go(path);
        await tester.pumpAndSettle();
        expect(router.routeInformationProvider.value.uri.path, '/kyc/status');
        expect(find.byKey(const Key('screen-REG-12')), findsOneWidget);
      }
      expect(f.postedKeys, isEmpty);
    },
  );
  testWidgets(
    'profile refresh reflects server status and permission revocation blocks review',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/profile');
      await tester.pumpAndSettle();
      expect(find.text('Identity verification: Approved'), findsOneWidget);
      f.currentVerification = false;
      f.investmentPermission = false;
      await tester.drag(
        find.byKey(const Key('screen-PROF-01')),
        const Offset(0, 400),
      );
      await tester.pumpAndSettle();
      expect(find.text('Identity verification: Under review'), findsOneWidget);
      router.go('/shipments/$fixtureListingId/invest');
      await tester.pumpAndSettle();
      expect(find.text('Verification required'), findsOneWidget);
      expect(f.postedKeys, isEmpty);
    },
  );
  testWidgets(
    'revoked investment permission disables confirmation even with cached eligible data',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      await review(tester, router);
      final access = BlocProvider.of<AccessBloc>(
        tester.element(find.text('Review your investment')),
      );
      f.investmentPermission = false;
      access.add(const AccessRefreshRequested());
      await tester.pumpAndSettle();
      await click(tester, 'Confirm investment');
      expect(f.postedKeys, isEmpty);
      expect(find.text('Investment confirmed'), findsNothing);
    },
  );
  testWidgets(
    'sign out discards the session access scope and next session reloads permissions',
    (tester) async {
      final f = InvestorFixture();
      final router = await start(tester, f);
      router.go('/profile');
      await tester.pumpAndSettle();
      final context = tester.element(find.byKey(const Key('screen-PROF-01')));
      final old = BlocProvider.of<AccessBloc>(context);
      final auth = BlocProvider.of<AuthBloc>(context);
      expect(old.state.canInvest, isTrue);
      auth.add(const AuthSignOutRequested());
      await tester.pumpAndSettle();
      expect(old.isClosed, isTrue);
      f.investmentPermission = false;
      auth.add(const AuthCredentialSubmitted('next-fixture'));
      await tester.pumpAndSettle();
      router.go('/profile');
      await tester.pumpAndSettle();
      final next = BlocProvider.of<AccessBloc>(
        tester.element(find.byKey(const Key('screen-PROF-01'))),
      );
      expect(identical(old, next), isFalse);
      expect(next.state.canInvest, isFalse);
    },
  );
  testWidgets('empty discovery is explicit and has no sample listings', (
    tester,
  ) async {
    final f = InvestorFixture(empty: true);
    final c = await start(tester, f);
    c.go('/shipments');
    await tester.pumpAndSettle();
    expect(find.text('No opportunities available'), findsOneWidget);
    expect(find.text('Open a sample shipment'), findsNothing);
  });
}
