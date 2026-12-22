import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/api/endpoints.dart';
import 'package:shehnat_investor/demo/demo_engine.dart';
import 'package:shehnat_investor/demo/demo_rules.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_comment_repository.dart';
import 'package:shehnat_investor/features/kyc/data/kyc_repository.dart';
import 'package:shehnat_investor/features/documents/data/document_inventory.dart';
import 'package:shehnat_investor/features/equity/data/equity_capital.dart';
import 'package:shehnat_investor/features/equity/data/equity_statement.dart';
import 'package:shehnat_investor/features/notifications/data/inbox.dart';
import 'package:shehnat_investor/features/profile/data/profile_repository.dart';
import 'package:shehnat_investor/features/top_up/data/top_up_history.dart';
import 'package:shehnat_investor/features/top_up/presentation/top_up_cubit.dart';
import 'package:shehnat_investor/features/withdrawal/data/bank_account_data.dart';
import 'package:shehnat_investor/features/withdrawal/data/bank_history.dart';
import 'package:shehnat_investor/features/withdrawal/data/withdrawal_data.dart';
import 'package:shehnat_investor/features/discovery/data/discovery_repository.dart';
import 'package:shehnat_investor/features/wallet_statement/domain/statement_period.dart';
import 'package:shehnat_investor/participation/data.dart';
import 'package:shehnat_investor/participation/submission.dart';
import 'package:shehnat_investor/registration/legal_consent_history.dart';
import 'package:shehnat_investor/registration/registration_state.dart';

import 'demo_support.dart';

class _NoStore implements PendingStore {
  @override
  Future<PendingContribution?> read(String a, String l) async => null;
  @override
  Future<void> write(String a, String l, PendingContribution p) async {}
  @override
  Future<void> clear(String a, String l) async {}
}

void main() {
  test('food-only demo shipment targets match bounded lot economics', () {
    final now = DateTime.utc(2027, 1, 10);
    for (var seed = 1; seed <= 100; seed++) {
      final engine = DemoEngine.fresh(now, seed: seed);
      engine.advance(now.add(const Duration(minutes: 12)));
      for (final deal in engine.deals) {
        final target = deal['target'] as int;
        expect(target, inInclusiveRange(4000000, 30000000));
        expect(target, (deal['demoLotCount'] as int) *
          ((deal['demoTonnesPerLot'] as int) * (deal['demoDollarsPerTonne'] as int) +
          (deal['demoHandlingDollarsPerLot'] as int)) * 100);
        expect(deal['originId'], isNot(deal['destinationId']));
        final food = demoFoodLots.expand((category) => category).firstWhere(
          (food) => (deal['name'] as String).startsWith('${food.name} to '));
        expect(deal['originId'], demoCountries.keys.elementAt(food.originIndex));
        expect(deal['demoDollarsPerTonne'], food.dollarsPerTonne);
      }
    }
  });
  late DemoHarness demo;
  setUp(() => demo = DemoHarness());

  /// Every screen's parser over the current state.
  Future<void> readEverything() async {
    final api = demo.api;
    final reads = InvestorReadRepository(api);
    final discovery = await DiscoveryRepository(api).load();
    expect(discovery.listings, isNotEmpty);
    await reads.listings();
    for (final listing in discovery.listings) {
      await reads.listing(listing.id);
      await reads.fundingAllocation(listing.id);
      await reads.progress(listing.id);
      await reads.participation(listing.id, _NoStore());
    }
    final portfolio = await reads.portfolio();
    for (final holding in portfolio.items) {
      await reads.holding(holding.id, versionId: holding.versionId);
      await reads.progress(holding.id, versionId: holding.versionId);
    }
    final returns = await reads.postedReturns();
    final summary = await reads.postedReturnsSummary();
    expect(
      postedStatementAgreement(summary, returns),
      PostedStatementAgreement.matches,
    );
    await reads.wallet();
    await reads.activity();
    await reads.transactions(limit: 5);
    await reads.transactions(
      period: StatementPeriod.parse('2026-01-01', '2027-12-31'),
    );
    TopUpHistory.fromJson(await api.topUpHistory());
    await WithdrawalData.load(api);
    for (final row in (await api.bankAccounts())['items'] as List) {
      OwnBankAccount.fromJson(row as Map<String, dynamic>);
    }
    BankHistoryPage.fromJson(await api.bankHistory());
    InboxPage.fromJson(await api.notifications());
    await DocumentInventory.load(api, current: () => true);
    await KycRepository(api).load();
    await loadRegistrationStates(api);
    await KycCommentRepository(
      api,
      '00000000-0000-7000-b000-000000000002',
      isCurrent: () => true,
    ).load();
    await LegalConsentHistory.load(api);
    await ProfileRepository(api, 'demo-investor').load();
    EquityAccess.fromJson(await api.equity());
    EquityStatement.fromJson(await api.equityStatement());
    EquityCapital.fromJson(await api.equityCapital());
    await api.categories();
    await api.listingOptions();
  }

  Future<String> openDeal() async =>
      (await DiscoveryRepository(demo.api).load()).listings.first.id;

  test(
    'the start state parses: USD 50,000, empty portfolio, 4 open deals',
    () async {
      await readEverything();
      final reads = InvestorReadRepository(demo.api);
      expect((await reads.wallet()).walletBalanceCents, '5000000');
      expect((await reads.portfolio()).items, isEmpty);
      expect((await reads.listings()), hasLength(4));
    },
  );

  test('a deal appears every 2 minutes and not before', () async {
    final before = demo.engine.deals.length;
    demo.pass(const Duration(seconds: 119));
    expect(demo.engine.deals.length, before);
    demo.pass(const Duration(seconds: 1));
    expect(demo.engine.deals.length, before + 1);
  });

  test(
    'a funded deal advances one stage every 5 to 10 seconds to completion',
    () {
      final id = demo.engine.deals.first['id'] as String;
      for (var i = 0; i < 2000; i++) {
        demo.pass(const Duration(seconds: 1));
      }
      final deal = demo.engine.deal(id);
      expect(deal['status'], 'completed');
      final times = [
        deal['fundedAt'] as int,
        for (final m in deal['milestones'] as List) m['at'] as int,
      ];
      expect(times, hasLength(7));
      for (var i = 1; i < times.length; i++) {
        expect(times[i] - times[i - 1], inInclusiveRange(5000, 10000));
      }
      expect(deal['sale'] as int, greaterThan(deal['target'] as int));
    },
  );

  test('investing moves money once and pays out with profit', () async {
    final id = await openDeal();
    final reads = InvestorReadRepository(demo.api);
    final detail = await reads.listing(id);
    final path = '/api/v1/listings/$id/contributions';
    final first = await demo.post(path, {'amountCents': '1000000'}, 'k1');
    ContributionReceipt.fromJson(first);
    final replay = await demo.post(path, {'amountCents': '1000000'}, 'k1');
    expect(replay['replayed'], isTrue);
    expect(replay['contributionId'], first['contributionId']);
    expect(
      (await demo.post(path, {'amountCents': '2000000'}, 'k1'))['http'],
      409,
    );

    expect((await reads.wallet()).walletBalanceCents, '4000000');
    expect((await reads.portfolio()).items.single.contributedCents, '1000000');
    expect(
      BigInt.parse((await reads.listing(id)).raisedCents),
      BigInt.parse(detail.raisedCents) + BigInt.from(1000000),
    );
    await readEverything();

    demo.pass(const Duration(minutes: 5));
    final posted = (await reads.postedReturns()).items.single;
    expect(BigInt.parse(posted.profitLossCents), greaterThan(BigInt.zero));
    expect(
      (await reads.wallet()).walletBalanceCents,
      '${4000000 + int.parse(posted.payoutCents)}',
    );
    expect((await reads.portfolio()).items.single.status, 'completed');
    final progress = await reads.progress(id);
    expect(progress.stage, 6);
    expect(progress.shipments.single.collection!.status, 'fully_paid');
    await readEverything();
  });

  test('investing more than the wallet or a closed deal is refused', () async {
    final id = await openDeal();
    demo.engine.state['wallet'] = 100;
    final path = '/api/v1/listings/$id/contributions';
    expect(
      (await demo.post(path, {'amountCents': '1000000'}, 'k2'))['code'],
      'insufficient_funds',
    );
    demo.pass(const Duration(minutes: 5));
    expect(
      (await demo.post(path, {'amountCents': '1000000'}, 'k3'))['code'],
      'funding_rejected',
    );
  });

  test(
    'add funds: proof then a simulated approval credits the wallet',
    () async {
      final receipt = FundingReceipt.fromJson(
        await demo.api.createFundingRequest(
          amountCents: '250000',
          idempotencyKey: 't1',
        ),
      );
      await demo.api.uploadFundingProof(
        id: receipt.id,
        filename: 'demo.pdf',
        mimeType: 'application/pdf',
        bytes: [1],
      );
      await readEverything();
      demo.pass(const Duration(seconds: 11));
      expect(demo.engine.wallet, 5250000);
      final history = TopUpHistory.fromJson(await demo.api.topUpHistory());
      expect(history.items.single.status, 'credited');
      await readEverything();
    },
  );

  test('withdraw: hold, approval, payout', () async {
    final bank = (await WithdrawalData.load(demo.api)).options.preferredBank!;
    final receipt = WithdrawalReceipt.fromJson(
      await demo.api.requestWithdrawal(
        bankId: bank.id,
        bankVersion: bank.version,
        amountCents: '100000',
        idempotencyKey: 'w1',
      ),
    );
    expect(receipt.status, 'pending');
    WithdrawalReceipt.fromJson(
      await demo.api.withdrawalOutcome(
        bankId: bank.id,
        bankVersion: bank.version,
        amountCents: '100000',
        idempotencyKey: 'w1',
      ),
    );
    expect((demo.engine.wallet, demo.engine.hold), (4900000, 100000));
    await readEverything();
    demo.pass(const Duration(seconds: 25));
    expect((demo.engine.wallet, demo.engine.hold), (4900000, 0));
    final paid = (await WithdrawalData.load(demo.api)).history.items.single;
    expect(paid.status, 'paid');
    await readEverything();
  });

  test('bank accounts: add, verify, set default, remove', () async {
    await demo.api.uploadDocument({'documentType': 'bank_proof'});
    final added = await demo.api.addBankAccount({
      'bankName': 'Second Bank',
      'accountHolderName': 'Sara Demo',
      'accountNumber': '123456789',
    });
    final id = added['id'] as String;
    demo.pass(const Duration(seconds: 11));
    await demo.api.setDefaultBankAccount(id, 2);
    expect((await WithdrawalData.load(demo.api)).options.preferredBank!.id, id);
    await demo.api.removeBankAccount(id, 2);
    expect((await WithdrawalData.load(demo.api)).options.banks, hasLength(1));
    await readEverything();
  });

  test('notifications can be read and the display name changed', () async {
    var inbox = InboxPage.fromJson(await demo.api.notifications());
    await demo.api.markNotificationRead(inbox.items.first.id);
    final after = InboxPage.fromJson(
      await demo.api.notifications(unread: true),
    );
    expect(int.parse(after.unreadCount), int.parse(inbox.unreadCount) - 1);
    final repository = ProfileRepository(demo.api, 'demo-investor');
    await repository.saveDisplayName(await repository.load(), 'New Name');
    expect((await repository.load()).party.displayName, 'New Name');
  });

  test('statement files carry their own hash', () async {
    for (final format in ['csv', 'pdf']) {
      final response = await demo.get(
        '/api/v1/me/wallet/statement?from=2026-01-01&through=2027-12-31&format=$format',
      );
      expect(response.statusCode, 200);
      expect(
        response.headers['x-statement-sha256'],
        '${sha256.convert(response.bodyBytes)}',
      );
      expect(
        await demo.api.walletStatement(
          from: '2026-01-01',
          through: '2027-12-31',
          format: format,
        ),
        isNotEmpty,
      );
      if (format == 'pdf') {
        expect(
          String.fromCharCodes(Uint8List.fromList(response.bodyBytes)),
          startsWith('%PDF-'),
        );
      }
    }
  });

  test('unknown routes return the backend error shape', () async {
    final response = await demo.get('/api/v1/nope');
    expect(response.statusCode, 404);
    expect(response.body, contains('"code":"not_found"'));
  });

  test('quantities are the lots times the tonnes in each lot', () async {
    final deal = demo.engine.deals.first;
    final response = await demo.get('/api/v1/listings/${deal['id']}/quantities');
    final tonnes =
        (deal['demoLotCount'] as int) * (deal['demoTonnesPerLot'] as int);
    expect(response.statusCode, 200);
    expect(
      response.body,
      contains('"items":[{"quantity":"$tonnes","unit":"MT"}]'),
    );
  });

  test('card quantities answer known listings and save nothing', () async {
    final deal = demo.engine.deals.first;
    final response = await demo.post('/api/v1/listings/quantities', {
      'items': [
        {'listingId': deal['id']},
        {'listingId': '00000000-0000-7000-8000-0000000000aa'},
      ],
    }, 'unused');
    expect(
      (response['items'] as List).map((i) => (i as Map)['listingId']),
      [deal['id']],
    );
  });

  test('every listed live endpoint is answered', () async {
    final id = demo.engine.deals.first['id'] as String;
    for (final endpoint in investorEndpoints.where(
      (e) => e.status == EndpointStatus.live,
    )) {
      // Commands, and reads that need an investment, are exercised above.
      if (endpoint.method != 'GET' || endpoint.path.contains(':listingId')) {
        continue;
      }
      final path = endpoint.path.replaceAll(':id', id);
      final query = path.endsWith('/statement')
          ? '?from=2026-01-01&through=2027-01-01&format=csv'
          : '';
      expect((await demo.get('$path$query')).statusCode, 200, reason: path);
    }
  });

  test('state survives a save and reload mid-journey', () async {
    final id = await openDeal();
    await demo.post('/api/v1/listings/$id/contributions', {
      'amountCents': '1000000',
    }, 'k1');
    demo.pass(const Duration(seconds: 20));
    final restored = DemoEngine.restore(demo.engine.encode())!;
    expect(restored.encode(), demo.engine.encode());
    final later = demo.now.add(const Duration(minutes: 5));
    restored.advance(later);
    demo.engine.advance(later);
    expect(restored.encode(), demo.engine.encode());
    expect(DemoEngine.restore('{"v":99}'), isNull);
    expect(DemoEngine.restore('not json'), isNull);
  });

  test('a long absence creates 10 deals, not 30, and skips no stage', () {
    final before = demo.engine.deals.length;
    demo.pass(const Duration(hours: 1));
    expect(demo.engine.deals.length, before + 10);
    for (final deal in demo.engine.deals.where(
      (d) => d['status'] == 'completed',
    )) {
      expect((deal['milestones'] as List).map((m) => m['stage']), [
        1,
        2,
        3,
        4,
        5,
        6,
      ]);
    }
  });

  test('saved state stays bounded over many days', () {
    for (var i = 0; i < 100; i++) {
      demo.pass(const Duration(hours: 1));
    }
    expect(demo.engine.deals.length, lessThan(70));
    expect(demo.engine.list('notices').length, lessThanOrEqualTo(200));
  });

  test('the demo never registers or submits KYC', () async {
    expect(
      () => demo.api.createApplication('identity_kyc'),
      throwsA(
        isA<ApiException>().having(
          (e) => e.code,
          'code',
          'demo_already_verified',
        ),
      ),
    );
  });
}
