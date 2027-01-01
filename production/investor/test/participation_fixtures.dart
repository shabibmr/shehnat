import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/l10n/instant_format.dart';

import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shehnat_investor/api/api_client.dart';
import 'package:shehnat_investor/features/authentication/domain/repositories/session_repository.dart';
import 'package:shehnat_investor/participation/submission.dart';

const fixtureListingId = '00000000-0000-4000-8000-000000000001';
final emptyReturnsSnapshot = List.filled(64, 'a').join();
final statementReturnsSnapshot = List.filled(64, 'b').join();
Map<String, dynamic> listingFixture() => {
  'id': fixtureListingId,
  'name': 'Agricultural goods',
  'category_id': 'food',
  'origin_country_id': 'IN',
  'destination_country_id': 'AE',
  'funding_target_cents': '100000',
  'expected_sale_cents': '120000',
  'minimum_investment_cents': '1000',
  'manager_capital_pct': '20.00',
  'investor_profit_pct': '60.00',
  'cycle_days': 45,
  'stage': 0,
  'status': 'live',
  'approved_version_id': 'version-1',
  'origin_name': 'India',
  'destination_name': 'United Arab Emirates',
  'raised_cents': '20000',
  'remaining_cents': '80000',
  'financial_rule_code': 'listing_settlement',
  'financial_rule_revision': 1,
};
Map<String, dynamic> holdingFixture() => {
  'id': fixtureListingId,
  'name': 'Agricultural goods',
  'status': 'live',
  'listing_version_id': 'version-1',
  'stage': 0,
  'contributed_cents': '5000',
  'refunded_cents': '0',
  'deal_amount_cents': '250000',
  'contribution_count': 1,
  'last_contribution_at': '2026-12-10T10:00:00.000Z',
  'contributions': [
    {
      'id': 'contribution-1',
      'amount_cents': '5000',
      'created_at': '2026-12-10T10:00:00.000Z',
      'ledger_transaction_id': 'journal-1',
      'refunded_cents': '0',
    },
  ],
  'hasMore': false,
};

class MemoryPendingStore implements PendingStore {
  final entries = <String, PendingContribution>{};
  @override
  Future<PendingContribution?> read(String a, String l) async =>
      entries['$a:$l'];
  @override
  Future<void> write(String a, String l, PendingContribution p) async {
    entries['$a:$l'] = p;
  }

  @override
  Future<void> clear(String a, String l) async {
    entries.remove('$a:$l');
  }
}

class InvestorFixture {
  InvestorFixture({
    this.enabled = true,
    this.failFirst = false,
    this.empty = false,
    this.verified = true,
    this.reject = false,
    this.shareholderWaived = false,
    this.invested = true,
  });
  final bool enabled, failFirst, empty, verified, reject, shareholderWaived;
  bool invested;
  Map<String, dynamic> disclosedListing() => {
    ...listingFixture(),
    'approved_version_id': approvedVersion,
    if (shareholderWaived) ...{
      'shareholder_listing': true,
      'deposit_waived': true,
      'stand_in_cents': '20000',
      'stand_in_bps': 2000,
      'shareholder_share_bps': 7500,
      'reserve_share_bps': 2500,
    },
  };
  Map<String, dynamic> fundingOverrides = {};
  Map<String, dynamic> participationWalletOverrides = {};
  Map<String, dynamic> participationListingOverrides = {};
  bool participationDetailDenied = false;
  bool? currentVerification;
  bool listingsFailure = false;
  List<Map<String, dynamic>> accountEvents = [];
  bool portfolioHasMore = false;
  Map<String, dynamic>? portfolioSummary;
  Map<String, dynamic>? progressScheduleFields;
  /// Answers a request instead of the fixture; null falls through.
  Future<http.Response?> Function(http.Request)? intercept;
  int quantitiesStatus = 200;
  /// Overrides the version the quantity route answers with.
  String? quantitiesVersionId;
  final quantityRequests = <String?>[];
  final summaryRequests = <List<Object?>>[];
  List<Map<String, dynamic>> quantityShipments = [];
  bool topUpFailure = false;
  bool bankOptionsFailure = false;
  bool bankOptionsHasMore = false;
  List<Map<String, dynamic>> moreBankOptions = [];
  List<Map<String, dynamic>> bankOptions = [];
  int bankOptionsReads = 0;
  List<Map<String, dynamic>> ownBanks = [];
  List<Map<String, dynamic>> moreOwnBanks = [];
  bool ownBanksFailure = false;
  String? addBankError;
  Completer<void>? bankUploadResponse;
  final bankUploadArrived = Completer<void>();
  bool badBankReceipt = false;
  int ownBankReads = 0;
  final bankUploads = <Map<String, dynamic>>[];
  final addedBanks = <Map<String, dynamic>>[];
  final removedBanks = <String>[];
  final defaultBanks = <Map<String, dynamic>>[];
  bool topUpHasMore = false;
  bool topUpInitiationEnabled = false;
  Map<String, dynamic>? topUpInstructions;
  int fundingPosts = 0;
  final fundingProofs = <Map<String, dynamic>>[];
  String? topUpCursor;
  List<Map<String, dynamic>> topUps = [];
  List<Map<String, dynamic>> olderTopUps = [];
  final topUpQueries = <Map<String, String>>[];
  int walletReads = 0;
  bool statementJourney = false;
  Map<String, dynamic>? returnsSummary;
  final statementQueries = <Map<String, String>>[];
  List<Map<String, dynamic>>? recentWalletItems;
  final portfolioQueries = <Map<String, String>>[];
  bool failStatementPage = false;
  bool hideFundedListing = false;
  int listingReads = 0;
  bool discoveryHasMore = false;
  String? discoveryContradictField;
  bool discoveryContradictContinuationOnly = false;
  final discoveryQueries = <Map<String, String>>[];
  final discoveryResponses = <String, Completer<void>>{};
  final discoveryRequested = <String, Completer<void>>{};
  bool investmentPermission = true;
  bool profilePermission = true;
  bool equityEligible = false;
  bool profileConflict = false;
  int profileVersion = 1;
  String profileName = 'Amina';
  final profilePatches = <Map<String, dynamic>>[];
  final store = MemoryPendingStore();
  final postedKeys = <String>[];
  final postedAmounts = <String>[];
  final postedReviews = <Map<String, dynamic>?>[];
  String approvedVersion = 'version-1';
  int writes = 0;
  bool committed = false;
  Completer<void>? contributionResponse;
  Map<String, dynamic>? contributionReceiptOverride;
  final contributionCommitted = Completer<void>();
  ApiClient client() => ApiClient(
    baseUrl: 'https://test.invalid',
    token: 'fixture',
    httpClient: MockClient((r) async {
      final overridden = await intercept?.call(r);
      if (overridden != null) return overridden;
      final path = r.url.path;
      Object body;
      if (r.method == 'PATCH' && path == '/api/v1/me/party') {
        profilePatches.add(
          Map<String, dynamic>.from(jsonDecode(r.body) as Map),
        );
        if (profileConflict ||
            profilePatches.last['version'] != profileVersion) {
          return http.Response(jsonEncode({'code': 'stale_version'}), 409);
        }
        if (!profilePermission) {
          return http.Response(jsonEncode({'code': 'forbidden'}), 403);
        }
        profileName = profilePatches.last['displayName'] as String;
        profileVersion++;
        body = {
          'id': 'party-1',
          'display_name': profileName,
          'version': profileVersion,
        };
      } else if (path == '/api/v1/me/bank-accounts' && r.method == 'GET') {
        ownBankReads++;
        if (ownBanksFailure) {
          return http.Response(jsonEncode({'code': 'unavailable'}), 503);
        }
        final after = r.url.queryParameters['after'];
        body = {
          'items': after == null ? ownBanks : moreOwnBanks,
          'nextCursor':
              after == null && moreOwnBanks.isNotEmpty && ownBanks.isNotEmpty
              ? ownBanks.last['id']
              : null,
        };
      } else if (path == '/api/v1/me/documents' && r.method == 'POST') {
        bankUploads.add(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
        if (!bankUploadArrived.isCompleted) bankUploadArrived.complete();
        final delayed = bankUploadResponse;
        if (delayed != null) await delayed.future;
        body = {'documentVersionId': 'proof-version-1'};
      } else if (path == '/api/v1/me/bank-accounts' && r.method == 'POST') {
        if (addBankError != null) {
          return http.Response(jsonEncode({'code': addBankError}), 409);
        }
        addedBanks.add(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
        body = {
          'id': 'bank-new',
          'status': badBankReceipt ? 'verified' : 'pending',
          'version': 1,
          'replayed': false,
        };
      } else if (path.startsWith('/api/v1/me/bank-accounts/') &&
          path.endsWith('/default')) {
        final posted = Map<String, dynamic>.from(jsonDecode(r.body) as Map);
        defaultBanks.add(posted);
        final id = path.substring(
          '/api/v1/me/bank-accounts/'.length,
          path.length - '/default'.length,
        );
        body = {
          'id': id,
          'version': posted['version'],
          'isDefault': true,
          'replayed': false,
        };
      } else if (path.startsWith('/api/v1/me/bank-accounts/') &&
          path.endsWith('/remove')) {
        removedBanks.add(path);
        ownBanks = [];
        body = {'id': 'bank-1', 'version': 2, 'removed': true};
      } else if (r.method == 'POST' && path.endsWith('/contributions')) {
        final key = r.headers['Idempotency-Key']!;
        final amount = (jsonDecode(r.body) as Map)['amountCents'] as String;
        postedKeys.add(key);
        postedAmounts.add(amount);
        final rawReview = (jsonDecode(r.body) as Map)['review'];
        postedReviews.add(
          rawReview == null
              ? null
              : Map<String, dynamic>.from(rawReview as Map),
        );
        // The pending intent must already be durable before the request starts.
        if (!store.entries.values.any(
          (p) =>
              p.key == key &&
              p.amountCents == amount &&
              jsonEncode(p.review?.toJson()) == jsonEncode(rawReview),
        )) {
          throw StateError('Request sent before pending intent was saved');
        }
        if (reject) {
          return http.Response(
            jsonEncode({'code': 'funding_rejected', 'requestId': 'r-1'}),
            409,
          );
        }
        if (!committed) {
          writes++;
          committed = true;
        }
        if (!contributionCommitted.isCompleted) {
          contributionCommitted.complete();
        }
        final delayed = contributionResponse;
        if (delayed != null) await delayed.future;
        if (failFirst && postedKeys.length == 1) {
          throw TimeoutException('Response lost after server commit');
        }
        body = {
          'contributionId': 'contribution-1',
          'journalId': 'journal-1',
          'replayed': postedKeys.length > 1,
          ...?contributionReceiptOverride,
        };
      } else if (path == '/api/v1/listings') {
        listingReads++;
        final params = r.url.queryParameters;
        discoveryQueries.add(params);
        final query = params['q'] ?? '';
        final requested = discoveryRequested[query];
        if (requested != null && !requested.isCompleted) requested.complete();
        final delayed = discoveryResponses[query];
        if (delayed != null) await delayed.future;
        if (listingsFailure) {
          return http.Response(jsonEncode({'code': 'unavailable'}), 503);
        }
        final unavailable = empty || (hideFundedListing && committed);
        final rows =
            [
              if (!unavailable) disclosedListing(),
              if (!unavailable && discoveryHasMore)
                {
                  ...disclosedListing(),
                  'id': '00000000-0000-4000-8000-000000000005',
                  'name': 'Second opportunity',
                },
            ].where((row) {
              bool matches(String parameter, String field) =>
                  params[parameter] == null || params[parameter] == row[field];
              return matches('categoryId', 'category_id') &&
                  matches('originCountryId', 'origin_country_id') &&
                  matches('destinationCountryId', 'destination_country_id') &&
                  [
                    row['name'].toString(),
                    'Food',
                    'India',
                    'United Arab Emirates',
                  ].any(
                    (value) =>
                        value.toLowerCase().contains(query.toLowerCase()),
                  );
            }).toList();
        final offset = int.parse(params['offset'] ?? '0');
        final limit = discoveryHasMore ? 1 : 100;
        final pageRows = rows.skip(offset).take(limit).toList();
        final field = discoveryContradictField;
        if (field != null &&
            pageRows.isNotEmpty &&
            (!discoveryContradictContinuationOnly || offset > 0)) {
          pageRows[0] = {...pageRows.first, field: 'different'};
        }
        body = {'items': pageRows, 'hasMore': rows.length > offset + limit};
      } else if (path == '/api/v1/listings/$fixtureListingId/funding') {
        body = {
          'id': fixtureListingId,
          'status': 'live',
          'target_cents': '100000',
          'raised_cents': '20000',
          'remaining_cents': '80000',
          'manager_deposit_cents': shareholderWaived ? '0' : '20000',
          'deposit_waived': shareholderWaived,
          'stand_in_cents': shareholderWaived ? '20000' : null,
          ...fundingOverrides,
        };
      } else if (path == '/api/v1/listings/$fixtureListingId') {
        if (participationDetailDenied) {
          return http.Response(jsonEncode({'code': 'forbidden'}), 403);
        }
        body = {...disclosedListing(), ...participationListingOverrides};
      } else if (path == '/api/v1/meta/categories') {
        body = {
          'items': [
            {'id': 'food', 'name': 'Food'},
          ],
        };
      } else if (path == '/api/v1/me') {
        body = {
          'id': 'account-1',
          'accountType': 'customer',
          'partyId': 'party-1',
          'permissions': [
            if (profilePermission) 'profile.own',
            'application.submit',
            if (investmentPermission) 'investment.create',
          ],
        };
      } else if (path == '/api/v1/me/party') {
        body = {
          'id': 'party-1',
          'display_name': profileName,
          'first_name': 'Amina',
          'status': 'active',
          'kyc_status': (currentVerification ?? verified)
              ? 'approved'
              : 'pending',
          'version': profileVersion,
          'equity_eligible': equityEligible,
        };
      } else if (path == '/api/v1/me/kyc/profile') {
        body = {
          'version': profileVersion,
          'firstName': 'Amina',
          'nationalityId': 'in',
          'residenceId': 'ae',
          'dateOfBirth': '1990-01-01',
        };
      } else if (path == '/api/v1/meta/countries') {
        body = {
          'items': [
            {'id': 'in', 'name': 'India'},
            {'id': 'ae', 'name': 'United Arab Emirates'},
            {'id': 'IN', 'name': 'India'},
            {'id': 'AE', 'name': 'United Arab Emirates'},
          ],
        };
      } else if (path == '/api/v1/me/applications') {
        body = {'items': []};
      } else if (path == '/api/v1/me/equity') {
        if (!equityEligible) {
          return http.Response(jsonEncode({'code': 'equity_forbidden'}), 403);
        }
        body = {
          'eligible': true,
          'capitalStatementAvailable': false,
          'financialExecutionEnabled': false,
        };
      } else if (path == '/api/v1/me/equity/capital') {
        if (!equityEligible) {
          return http.Response(jsonEncode({'code': 'equity_forbidden'}), 403);
        }
        body = {
          'items': [
            {
              'id': '00000000-0000-0000-0000-000000000002',
              'entry_kind': 'withdrawal',
              'amount_cents': '-250000',
              'effective_date': '2026-12-02',
              'recorded_at': '2026-12-02T00:00:00Z',
            },
            {
              'id': '00000000-0000-0000-0000-000000000001',
              'entry_kind': 'opening_balance',
              'amount_cents': '1000000',
              'effective_date': '2026-12-01',
              'recorded_at': '2026-12-01T00:00:00Z',
            },
          ],
          'nextCursor': null,
          'balanceCents': '750000',
          'currency': 'USD',
          'source': 'admin_recorded',
          'ledgerPosted': false,
        };
      } else if (path == '/api/v1/me/equity/treasury') {
        if (!equityEligible) {
          return http.Response(jsonEncode({'code': 'equity_forbidden'}), 403);
        }
        body = {
          'currency': 'USD',
          'items': [],
          'nextCursor': null,
          'financialExecutionEnabled': false,
          'capitalStatementAvailable': false,
        };
      } else if (path == '/api/v1/me/activity') {
        body = {'items': accountEvents};
      } else if (path == '/api/v1/me/wallet') {
        walletReads++;
        body = {
          'currency': 'USD',
          'walletBalanceCents': committed ? '95000' : '100000',
          'withdrawalHoldCents': '0',
          'complianceHoldCents': '0',
          'withdrawalRestricted': false,
          'financialExecutionEnabled': enabled,
          ...participationWalletOverrides,
        };
      } else if (path == '/api/v1/me/withdrawals/options/page') {
        bankOptionsReads++;
        if (bankOptionsFailure) {
          return http.Response(jsonEncode({'code': 'unavailable'}), 503);
        }
        final more = r.url.queryParameters.containsKey('after');
        final hasMore = !more && bankOptionsHasMore;
        body = {
          'requestEnabled': false,
          'externalPayoutEnabled': false,
          'maxAmountCents': '1000000000',
          'banks': more ? moreBankOptions : bankOptions,
          'hasMoreBanks': hasMore,
          'nextBankCursor': hasMore ? bankOptions.last['id'] : null,
        };
      } else if (path == '/api/v1/me/withdrawals') {
        body = {'items': [], 'hasMore': false, 'externalPayoutEnabled': false};
      } else if (r.method == 'GET' && path == '/api/v1/me/wallet/top-ups') {
        topUpQueries.add(r.url.queryParameters);
        if (topUpFailure) {
          return http.Response(jsonEncode({'code': 'unavailable'}), 503);
        }
        final older = r.url.queryParameters.containsKey('before');
        body = {
          'currency': 'USD',
          'initiationEnabled': topUpInitiationEnabled,
          'unavailableReason':
              topUpInitiationEnabled && topUpInstructions != null
              ? 'manual_bank_awaiting_staff_verification'
              : 'payment_provider_not_configured',
          'items': older ? olderTopUps : topUps,
          'hasMore': !older && topUpHasMore,
          'nextCursor': older ? null : topUpCursor,
          if (topUpInstructions != null) 'instructions': topUpInstructions,
        };
      } else if (r.method == 'POST' && path == '/api/v1/me/wallet/top-ups') {
        final key = r.headers['Idempotency-Key'];
        if (key == null || key.isEmpty) {
          return http.Response(
            jsonEncode({'code': 'idempotency_key_required'}),
            400,
          );
        }
        fundingPosts++;
        final amount = (jsonDecode(r.body) as Map)['amountCents'];
        body = {
          'id': '00000000-0000-4000-8000-000000000099',
          'status': 'awaiting_proof',
          'amountCents': amount,
          'paymentReference': 'SN0123456789ABCDEF',
          'replayed': fundingPosts > 1,
          'instructions': ?topUpInstructions,
        };
      } else if (r.method == 'POST' &&
          path.startsWith('/api/v1/me/wallet/top-ups/') &&
          path.endsWith('/proof')) {
        fundingProofs.add(Map<String, dynamic>.from(jsonDecode(r.body) as Map));
        final id = path.split('/')[path.split('/').length - 2];
        body = {'id': id, 'status': 'awaiting_review', 'replayed': false};
      } else if (path == '/api/v1/me/wallet/transactions') {
        statementQueries.add(r.url.queryParameters);
        final recent = recentWalletItems;
        if (r.url.queryParameters['limit'] == '5' && recent != null) {
          final items = recent.take(5).toList();
          body = {
            'items': items,
            'nextCursor': recent.length > items.length
                ? items.last['id']
                : null,
          };
        } else if (!statementJourney) {
          body = {'items': [], 'nextCursor': null};
        } else {
          const latest = '00000000-0000-4000-8000-000000000003';
          const older = '00000000-0000-4000-8000-000000000002';
          Map<String, dynamic> row(String id, String kind, String amount) => {
            'id': id,
            'kind': kind,
            'amount_cents': amount,
            'account_kind': 'wallet',
            'posted_at': '2026-12-10T10:00:00Z',
          };
          if (r.url.queryParameters['before'] != null && failStatementPage) {
            return http.Response(jsonEncode({'code': 'unavailable'}), 503);
          }
          if (r.url.queryParameters['direction'] == 'credit') {
            body = {
              'items': [row(older, 'synthetic_credit', '10001')],
              'nextCursor': null,
            };
          } else if (r.url.queryParameters['before'] == latest) {
            body = {
              'items': [row(older, 'synthetic_credit', '10001')],
              'nextCursor': null,
            };
          } else {
            body = {
              'items': [row(latest, 'listing_investor_funding', '-5001')],
              'nextCursor': latest,
            };
          }
        }
      } else if (path == '/api/v1/me/returns/summary') {
        final snapshot = statementJourney
            ? statementReturnsSnapshot
            : emptyReturnsSnapshot;
        body =
            returnsSummary ??
            (statementJourney
                ? {
                    'allocationCount': '1',
                    'capitalCents': '5000',
                    'profitLossCents': '-101',
                    'payoutCents': '4899',
                    'snapshot': snapshot,
                  }
                : {
                    'allocationCount': '0',
                    'capitalCents': '0',
                    'profitLossCents': '0',
                    'payoutCents': '0',
                    'snapshot': snapshot,
                  });
      } else if (path == '/api/v1/me/returns') {
        body = {
          'items': [
            if (statementJourney)
              {
                'allocation_id': 'allocation-1',
                'listing_id': fixtureListingId,
                'listing_version_id': 'version-1',
                'contribution_id': 'contribution-1',
                'capital_cents': '5000',
                'profit_loss_cents': '-101',
                'payout_cents': '4899',
                'posted_at': '2026-12-10T10:00:00Z',
              },
          ],
          'hasMore': false,
          'snapshot': statementJourney
              ? statementReturnsSnapshot
              : emptyReturnsSnapshot,
        };
      } else if (path == '/api/v1/listings/quantities') {
        final asked = (jsonDecode(r.body) as Map)['items'] as List;
        summaryRequests.add(asked);
        final all = [for (final s in quantityShipments) ...s['items'] as List];
        body = {
          'items': [
            for (final item in asked)
              {
                'listingId': (item as Map)['listingId'],
                'listingVersionId':
                    quantitiesVersionId ?? item['versionId'] ?? 'version-1',
                'lines': all.take(3).toList(),
                'moreLines': all.length > 3 ? all.length - 3 : 0,
              },
          ],
        };
      } else if (path == '/api/v1/listings/$fixtureListingId/quantities') {
        quantityRequests.add(r.url.queryParameters['versionId']);
        if (quantitiesStatus != 200) {
          return http.Response(
            jsonEncode({'code': 'quantities_unavailable'}),
            quantitiesStatus,
          );
        }
        body = {
          'listingId': fixtureListingId,
          'listingVersionId':
              quantitiesVersionId ??
              r.url.queryParameters['versionId'] ??
              'version-1',
          'currency': 'USD',
          'dealAmountCents': '100000',
          'shipments': quantityShipments,
        };
      } else if (path == '/api/v1/listings/$fixtureListingId/progress') {
        body = {
          'listingId': fixtureListingId,
          if (r.url.queryParameters['versionId'] != null)
            'listingVersionId': 'version-1',
          'stage': 1,
          'expectedCostCents': '100000',
          'expectedSaleCents': '120000',
          'paidExpenseCents': '1000',
          'receivedSaleCents': '0',
          'shipments': [],
          ...?progressScheduleFields,
        };
      } else if (path == '/api/v1/me/portfolio') {
        portfolioQueries.add(r.url.queryParameters);
        // Holdings begin with a contribution for an investor who had none.
        final holds = invested || postedKeys.isNotEmpty;
        final later = r.url.queryParameters['offset'] != null;
        body = {
          'items': [
            if (!holds)
              ...[]
            else if (statementJourney && later)
              {
                ...holdingFixture(),
                'id': '00000000-0000-4000-8000-000000000004',
                'name': 'Second shipment',
              }
            else
              holdingFixture(),
          ],
          'hasMore': statementJourney ? !later : portfolioHasMore,
          if (portfolioSummary != null) 'summary': portfolioSummary,
        };
      } else if (path == '/api/v1/me/portfolio/$fixtureListingId' &&
          (invested || postedKeys.isNotEmpty)) {
        body = holdingFixture();
      } else {
        return http.Response(jsonEncode({'code': 'not_found'}), 404);
      }
      return http.Response(
        jsonEncode(body),
        200,
        headers: {'content-type': 'application/json'},
      );
    }),
  );
}

class FixtureSessionRepository implements SessionRepository {
  FixtureSessionRepository({String? initialCredential})
    : _credential = initialCredential;

  String? _credential;

  @override
  Future<SessionAccount?> restore() async {
    final credential = _credential;
    return credential == null
        ? null
        : SessionAccount(accountId: 'account-1', credential: credential);
  }

  @override
  Future<SessionAccount> authenticate(String credential) async {
    if (credential.isEmpty) throw StateError('Missing credential');
    _credential = credential;
    return SessionAccount(accountId: 'account-1', credential: credential);
  }

  @override
  Future<void> signOut() async {
    _credential = null;
  }
}

/// The screen's wording for a server instant, in this machine's time zone.
String shown(WidgetTester tester, String instant) =>
    formatInstantText(tester.element(find.byType(Scaffold).last), instant);

/// The tappable shipment rows on My Shipments.
Finder holdingRows() => find.byWidgetPredicate(
  (widget) =>
      widget is InkWell &&
      widget.key is ValueKey<String> &&
      (widget.key! as ValueKey<String>).value.startsWith('holding-'),
);
