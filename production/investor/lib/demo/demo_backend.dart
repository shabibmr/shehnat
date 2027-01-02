import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

import 'demo_engine.dart';
import 'demo_rules.dart';
import 'demo_statement.dart';

const _partyId = '00000000-0000-7000-b000-000000000001';
const _applicationId = '00000000-0000-7000-b000-000000000002';
const _ruleCode = 'demo_ordinary';

Json _items(List<Object?> items, [Json more = const {}]) => <String, dynamic>{
  'items': items,
  ...more,
};

String _hash(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

String _sum(Iterable<int> values) => values.fold(0, (a, b) => a + b).toString();

/// Answers `/api/v1/...` from the [engine]. No request leaves the device.
class DemoBackend extends http.BaseClient {
  DemoBackend(this.engine, {DateTime Function()? clock, this.onCommand})
    : clock = clock ?? DateTime.now;

  DemoEngine Function() engine;
  final DateTime Function() clock;

  /// Called after anything that may have changed the state.
  final void Function()? onCommand;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final bytes = await request.finalize().toBytes();
    final e = engine()..advance(clock());
    try {
      final path = request.url.pathSegments.skip(2).toList(); // api, v1
      final query = request.url.queryParameters;
      if (request.url.path.endsWith('/me/wallet/statement')) {
        return _statement(e, query);
      }
      if (request.url.path.endsWith('/me/portfolio/statement')) {
        return _tradesStatement(e, query);
      }
      if (request.url.path.endsWith('/me/returns/statement')) {
        return _returnsStatement(e, query);
      }
      final body = bytes.isEmpty
          ? <String, dynamic>{}
          : jsonDecode(utf8.decode(bytes)) as Json;
      // Sent as POST for its body, but it changes nothing.
      final read =
          request.method == 'GET' ||
          request.url.path.endsWith('/listings/quantities');
      final result = request.method == 'GET'
          ? _get(e, path, query)
          : read
          ? _summaries(e, body)
          : _command(e, path, body, request.headers['Idempotency-Key']);
      if (!read) onCommand?.call();
      return _reply(200, utf8.encode(jsonEncode(result)));
    } on DemoError catch (error) {
      return _reply(
        error.status,
        utf8.encode(jsonEncode({'code': error.code, 'requestId': 'demo'})),
      );
    }
  }

  http.StreamedResponse _reply(
    int status,
    List<int> bytes, [
    Map<String, String> headers = const {'content-type': 'application/json'},
  ]) => http.StreamedResponse(Stream.value(bytes), status, headers: headers);

  Json? _userParty(DemoEngine e) =>
      (e.state['user'] as Json?)?['party'] as Json?;

  /// The user's own identity details; blank where they have not given them.
  Json _profile(DemoEngine e) {
    final user = e.state['user'] as Json?;
    return <String, dynamic>{
      if (user?['profile'] case final Json profile)
        ...profile
      else ...{
        'firstName': _userParty(e)?['first_name'] ?? 'Demo',
        'lastName': _userParty(e)?['last_name'] ?? 'Investor',
      },
      'version': e.state['partyVersion'],
    };
  }

  // ---- reads -------------------------------------------------------------

  Json _get(DemoEngine e, List<String> p, Map<String, String> q) => switch (p) {
    ['me'] => <String, dynamic>{
      'id': demoAccountId,
      'accountType': 'customer',
      'partyId': _partyId,
      'permissions': ['investment.create', 'profile.own'],
    },
    ['me', 'party'] => <String, dynamic>{
      'id': _partyId,
      'first_name': _userParty(e) == null
          ? 'Demo'
          : _userParty(e)!['first_name'],
      'last_name': _userParty(e) == null
          ? 'Investor'
          : _userParty(e)!['last_name'],
      'display_name': e.state['displayName'],
      'preferred_language': 'en',
      'status': 'active',
      'kyc_status': 'approved',
      'equity_eligible': true,
      'version': e.state['partyVersion'],
    },
    ['meta', 'categories'] => _names(demoCategories),
    ['meta', 'countries'] => _names({
      ...demoCountries,
      ...?((e.state['user'] as Json?)?['countries'] as Map?)
          ?.cast<String, String>(),
    }),
    ['meta', 'listing-options'] => <String, dynamic>{
      'categories': _names(demoCategories)['items'],
      'countries': _names(demoCountries)['items'],
    },
    ['listings'] => _listings(e, q),
    ['listings', final id] => _detail(e, e.deal(id)),
    ['listings', final id, 'funding'] => _funding(e, e.deal(id)),
    ['listings', final id, 'progress'] => _progress(e, e.deal(id)),
    ['listings', final id, 'quantities'] => _quantities(e.deal(id)),
    ['me', 'portfolio'] => _portfolio(e, q),
    ['me', 'portfolio', final id] => _holding(e, e.deal(id), q),
    ['me', 'returns'] => _returns(e, q),
    ['me', 'returns', 'summary'] => _returnsSummary(e),
    ['me', 'wallet'] => <String, dynamic>{
      'currency': 'USD',
      'walletBalanceCents': '${e.wallet}',
      'withdrawalHoldCents': '${e.hold}',
      'complianceHoldCents': '0',
      'withdrawalRestricted': false,
      'financialExecutionEnabled': true,
    },
    ['me', 'wallet', 'transactions'] => _transactions(e, q),
    ['me', 'wallet', 'top-ups'] => _topUps(e),
    ['me', 'withdrawals'] => _withdrawals(e, q),
    ['me', 'withdrawals', 'options', 'page'] => _withdrawalOptions(e),
    ['me', 'bank-accounts'] => _banks(e),
    ['me', 'bank-accounts', 'history'] => _bankHistory(e),
    ['me', 'activity'] => _activity(e),
    ['me', 'notifications'] => _notifications(e, q),
    ['me', 'notification-preferences'] => <String, dynamic>{
      'identity': true,
      'investments': true,
      'shipments': true,
      'money': true,
    },
    ['me', 'documents'] => _items([
      for (final d in e.list('documents').reversed.take(100))
        {
          'id': d['id'],
          'document_type': d['type'],
          'status': d['status'],
          'created_at': DemoEngine.iso(d['at'] as int),
        },
    ]),
    ['me', 'applications'] => _items([
      {
        'id': _applicationId,
        'application_type': 'identity_kyc',
        'status': 'approved',
        'current_revision': 1,
        'version': 3,
      },
    ]),
    ['applications', _, 'comments'] => _items([], {'nextBefore': null}),
    ['me', 'kyc', 'profile'] => _profile(e),
    ['me', 'kyc', 'renewal'] => <String, dynamic>{
      'idExpiryDate': null,
      'canSubmit': false,
      'status': null,
      'decisionReason': null,
      'submittedAt': null,
      'preparedDocuments': <Json>[],
    },
    ['me', 'kyc', 'evidence'] => _items([
      for (final d in e.list('documents').take(2))
        {
          'documentType': d['type'],
          'documentVersionId': d['id'],
          'filename': 'demo-${d['type']}.pdf',
          'scanStatus': 'clean',
        },
    ]),
    ['me', 'kyc', 'legal-documents'] => <String, dynamic>{
      'ready': true,
      'items': [
        for (final (i, code, name) in [
          (1, 'terms_of_service', 'Demo terms of service'),
          (2, 'privacy_notice', 'Demo privacy notice'),
        ])
          {
            'id': '00000000-0000-7000-c000-00000000000$i',
            'code': code,
            'title': name,
            'body': 'Sample text for the demo. It is not a legal agreement.',
            'revision': 1,
            'locale': 'en',
            'accepted': true,
          },
      ],
    },
    ['me', 'consents'] => _items(
      [
        for (final (i, code) in [
          (2, 'privacy_notice'),
          (1, 'terms_of_service'),
        ])
          {
            'id': '00000000-0000-7000-d000-00000000000$i',
            'legalDocumentId': '00000000-0000-7000-c000-00000000000$i',
            'code': code,
            'locale': 'en',
            'revision': 1,
            'contentHash': _hash(code),
            'acceptedAt': DemoEngine.iso(e.state['startedAt'] as int),
          },
      ],
      {'nextBefore': null},
    ),
    ['me', 'equity'] => <String, dynamic>{
      'eligible': true,
      'capitalStatementAvailable': false,
      'financialExecutionEnabled': false,
    },
    ['me', 'equity', 'treasury'] => _items(
      [
        for (final x in e.list('equity').reversed)
          {
            'id': x['id'],
            'amount_cents': '${x['amount']}',
            'posted_at': DemoEngine.iso(x['at'] as int),
            'ledger_transaction_id': x['journalId'],
          },
      ],
      {
        'nextCursor': null,
        'currency': 'USD',
        'capitalStatementAvailable': false,
        'financialExecutionEnabled': false,
      },
    ),
    ['me', 'equity', 'capital'] => _items(
      [
        {
          'id': '00000000-0000-7000-e000-000000000001',
          'entry_kind': 'opening_balance',
          'amount_cents': '2500000',
          'effective_date': DemoEngine.iso(e.state['startedAt'] as int)
              .substring(0, 10),
          'recorded_at': DemoEngine.iso(e.state['startedAt'] as int),
        },
      ],
      {
        'nextCursor': null,
        'balanceCents': '2500000',
        'currency': 'USD',
        'source': 'admin_recorded',
        'ledgerPosted': false,
      },
    ),
    ['auth', 'registration-eligibility'] => <String, dynamic>{
      'eligible': false,
    },
    _ => throw DemoError(404, 'not_found'),
  };

  Json _names(Map<String, String> names) => _items([
    for (final entry in names.entries) {'id': entry.key, 'name': entry.value},
  ]);

  Json _summary(DemoEngine e, Json d) => <String, dynamic>{
    'id': d['id'],
    'name': d['name'],
    'category_id': d['categoryId'],
    'origin_country_id': d['originId'],
    'destination_country_id': d['destinationId'],
    'funding_target_cents': '${d['target']}',
    'expected_sale_cents': '${d['expectedSale']}',
    'minimum_investment_cents': '${d['minimum']}',
    'manager_capital_pct': '${d['managerPct']}',
    'investor_profit_pct': '${d['poolPct']}',
    'cycle_days': d['cycleDays'],
    'stage': d['stage'],
    // 7 to 30 days after posting, steady for each deal.
    'trade_start_date': DemoEngine.iso(
      (d['createdAt'] as int) +
          Duration(days: 7 + (d['cycleDays'] as int) % 24).inMilliseconds,
    ).substring(0, 10),
  };

  /// Only deals still open to investment, newest first.
  Json _listings(DemoEngine e, Map<String, String> q) {
    final search = (q['q'] ?? '').toLowerCase();
    bool wanted(Json d) =>
        d['status'] == 'live' &&
        d['fundedAt'] == null &&
        (search.isEmpty ||
            (d['name'] as String).toLowerCase().contains(search)) &&
        (q['categoryId'] == null || d['categoryId'] == q['categoryId']) &&
        (q['originCountryId'] == null ||
            d['originId'] == q['originCountryId']) &&
        (q['destinationCountryId'] == null ||
            d['destinationId'] == q['destinationCountryId']);
    final rows = e.deals.reversed.where(wanted).toList();
    final offset = int.tryParse(q['offset'] ?? '') ?? 0;
    return _items(
      [for (final d in rows.skip(offset).take(100)) _summary(e, d)],
      {'hasMore': offset + 100 < rows.length},
    );
  }

  Json _detail(DemoEngine e, Json d) => <String, dynamic>{
    ..._summary(e, d),
    'status': d['status'],
    'listing_number': 'DEMO-${(d['id'] as String).substring(32)}',
    'approved_version_id': d['versionId'],
    'origin_name': demoCountries[d['originId']],
    'destination_name': demoCountries[d['destinationId']],
    'raised_cents': '${e.raised(d)}',
    'remaining_cents': '${e.remaining(d)}',
    'financial_rule_code': _ruleCode,
    'financial_rule_revision': 1,
  };

  Json _funding(DemoEngine e, Json d) => <String, dynamic>{
    'id': d['id'],
    'status': d['status'],
    'target_cents': '${d['target']}',
    'raised_cents': '${e.raised(d)}',
    'remaining_cents': '${e.remaining(d)}',
    'manager_deposit_cents': '${e.managerCapital(d)}',
    'deposit_waived': false,
  };

  Json _quantities(Json d) => <String, dynamic>{
    'listingId': d['id'],
    'listingVersionId': d['versionId'],
    'currency': 'USD',
    'dealAmountCents': '${d['target']}',
    'shipments': [
      {
        'number': 1,
        'items': [
          {
            'quantity':
                '${(d['demoLotCount'] as int) * (d['demoTonnesPerLot'] as int)}',
            'unit': 'MT',
          },
        ],
      },
    ],
  };

  /// Unknown listings are left out, as the server leaves out refused ones.
  Json _summaries(DemoEngine e, Json body) => _items([
    for (final item in (body['items'] as List).cast<Json>())
      for (final d in e.deals.where((d) => d['id'] == item['listingId']))
        {
          'listingId': d['id'],
          'listingVersionId': d['versionId'],
          'lines': (_quantities(d)['shipments'] as List).first['items'],
          'moreLines': 0,
        },
  ]);

  Json _progress(DemoEngine e, Json d) {
    final stage = d['stage'] as int;
    final sold = stage >= 5;
    final funded = d['fundedAt'] as int?;
    final sale = sold ? '${d['sale']}' : null;
    return <String, dynamic>{
      'listingId': d['id'],
      'listingVersionId': d['versionId'],
      'stage': stage,
      'expectedCostCents': '${d['target']}',
      'expectedSaleCents': '${d['expectedSale']}',
      'paidExpenseCents': stage >= 1 ? '${d['target']}' : '0',
      'receivedSaleCents': sale ?? '0',
      'originalCycleDays': d['cycleDays'],
      'effectiveCycleDays': d['cycleDays'],
      'schedule': {
        'originalCycleDays': d['cycleDays'],
        'effectiveCycleDays': d['cycleDays'],
        'fundedAt': funded == null ? null : DemoEngine.iso(funded),
        'revisedExpectedAt': funded == null
            ? null
            : DemoEngine.iso(funded + (d['cycleDays'] as int) * 86400000),
        'late': false,
      },
      'shipments': [
        {
          'number': 1,
          'name': d['name'],
          'plannedStartDays': 0,
          'stage': stage,
          'milestones': [
            for (final m in (d['milestones'] as List).cast<Json>())
              {
                'stage': m['stage'],
                'recordedAt': DemoEngine.iso(m['at'] as int),
              },
          ],
          'collection': {
            'collectionStatus': sold ? 'fully_paid' : 'awaiting_sale',
            'collectionClosed': sold,
            'expectedSaleCents': sold ? '${d['expectedSale']}' : null,
            'invoiceAmountCents': sale,
            'receivedCents': sale,
            'approvedShortfallCents': sold ? '0' : null,
            'outstandingCents': sold ? '0' : null,
          },
        },
      ],
    };
  }

  // ---- portfolio and returns ---------------------------------------------

  Json _holdingRow(DemoEngine e, Json d) {
    final mine = (d['mine'] as List).cast<Json>();
    return <String, dynamic>{
      'id': d['id'],
      'name': d['name'],
      'listing_version_id': d['versionId'],
      'deal_amount_cents': '${d['target']}',
      'status': d['status'],
      'contributed_cents': '${e.mine(d)}',
      'refunded_cents': '0',
      'contribution_count': mine.length,
      'stage': d['stage'],
      'last_contribution_at': DemoEngine.iso(mine.last['at'] as int),
    };
  }

  Json _portfolio(DemoEngine e, Map<String, String> q) {
    final held = e.deals.reversed.where(e.invested).toList();
    final done = held.where((d) => d['status'] == 'completed').length;
    final offset = int.tryParse(q['offset'] ?? '') ?? 0;
    return _items(
      [for (final d in held.skip(offset)) _holdingRow(e, d)],
      {
        'hasMore': false,
        'summary': {
          'contributedCents': _sum(held.map(e.mine)),
          'refundedCents': '0',
          'holdingCount': '${held.length}',
          'statusCounts': {
            'live': '${held.length - done}',
            'completed': '$done',
            'other': '0',
          },
        },
      },
    );
  }

  Json _holding(DemoEngine e, Json d, Map<String, String> q) {
    if (!e.invested(d)) throw DemoError(404, 'not_found');
    final offset = int.tryParse(q['offset'] ?? '') ?? 0;
    return <String, dynamic>{
      ..._holdingRow(e, d),
      'contributions': [
        for (final c in (d['mine'] as List).cast<Json>().reversed.skip(offset))
          {
            'id': c['id'],
            'amount_cents': '${c['amount']}',
            'created_at': DemoEngine.iso(c['at'] as int),
            'ledger_transaction_id': c['journalId'],
          },
      ],
      'hasMore': false,
    };
  }

  List<Json> _allocations(DemoEngine e) {
    final settled = [
      for (final d in e.deals)
        if (d['status'] == 'completed')
          for (final c in (d['mine'] as List).cast<Json>())
            <String, dynamic>{
              'allocation_id': c['allocationId'],
              'listing_id': d['id'],
              'listing_version_id': d['versionId'],
              'contribution_id': c['id'],
              'capital_cents': '${c['amount']}',
              'profit_loss_cents': '${c['profit']}',
              'payout_cents': '${c['payout']}',
              'posted_at': DemoEngine.iso(d['settledAt'] as int),
            },
    ];
    settled.sort(
      (a, b) => (b['allocation_id'] as String).compareTo(
        a['allocation_id'] as String,
      ),
    );
    return settled;
  }

  Json _returns(DemoEngine e, Map<String, String> q) {
    final rows = _allocations(e);
    final offset = int.tryParse(q['offset'] ?? '') ?? 0;
    return _items(rows.skip(offset).toList(), {
      'hasMore': false,
      'snapshot': _hash(rows),
    });
  }

  Json _returnsSummary(DemoEngine e) {
    final rows = _allocations(e);
    String total(String key) =>
        _sum(rows.map((r) => int.parse(r[key] as String)));
    return <String, dynamic>{
      'allocationCount': '${rows.length}',
      'capitalCents': total('capital_cents'),
      'profitLossCents': total('profit_loss_cents'),
      'payoutCents': total('payout_cents'),
      'snapshot': _hash(rows),
    };
  }

  // ---- money records -----------------------------------------------------

  Json _row(Json t) => <String, dynamic>{
    'id': t['id'],
    'kind': t['kind'],
    'posted_at': DemoEngine.iso(t['at'] as int),
    'amount_cents': '${t['amount']}',
    'account_kind': 'wallet',
  };

  String _day(Json t) => DemoEngine.iso(t['at'] as int).substring(0, 10);

  Json _transactions(DemoEngine e, Map<String, String> q) {
    final all = e.list('txns').reversed.toList();
    final from = q['from'], through = q['through'];
    final inPeriod = from == null || through == null
        ? all
        : all
              .where(
                (t) =>
                    _day(t).compareTo(from) >= 0 &&
                    _day(t).compareTo(through) <= 0,
              )
              .toList();
    final before = q['before'];
    final rows = inPeriod
        .where(
          (t) =>
              (q['kind'] == null || t['kind'] == q['kind']) &&
              (q['direction'] != 'credit' || (t['amount'] as int) > 0) &&
              (q['direction'] != 'debit' || (t['amount'] as int) < 0) &&
              (before == null || (t['id'] as String).compareTo(before) < 0),
        )
        .toList();
    final limit = int.tryParse(q['limit'] ?? '') ?? 50;
    final page = rows.take(limit).toList();
    final result = _items(page.map(_row).toList(), {
      'nextCursor': rows.length > page.length ? page.last['id'] : null,
    });
    if (from != null && through != null) {
      final opening = all
          .where((t) => _day(t).compareTo(from) < 0)
          .fold(0, (sum, t) => sum + (t['amount'] as int));
      final amounts = inPeriod.map((t) => t['amount'] as int);
      final credits = amounts.where((a) => a > 0).fold(0, (a, b) => a + b);
      final debits = -amounts.where((a) => a < 0).fold(0, (a, b) => a + b);
      result['summary'] = {
        'from': from,
        'through': through,
        'currency': 'USD',
        'asOf': DemoEngine.iso(e.now),
        'snapshot': _hash([from, through, inPeriod, e.hold]),
        'journalCount': '${inPeriod.length}',
        'openingCents': '$opening',
        'creditsCents': '$credits',
        'debitsCents': '$debits',
        'closingCents': '${opening + credits - debits}',
        'withdrawalHoldCents': '${e.hold}',
        'complianceHoldCents': '0',
      };
    }
    return result;
  }

  http.StreamedResponse _statement(DemoEngine e, Map<String, String> q) {
    final report = _transactions(e, {
      'from': q['from'] ?? '',
      'through': q['through'] ?? '',
      'limit': '1000000',
    });
    String usd(Object? cents) {
      final value = int.parse(cents as String);
      return '${value < 0 ? '-' : ''}${value.abs() ~/ 100}.${(value.abs() % 100).toString().padLeft(2, '0')}';
    }

    final rows = [
      ['Posted at', 'Type', 'Amount USD', 'Reference'],
      for (final t in (report['items'] as List).cast<Json>())
        [
          t['posted_at'] as String,
          t['kind'] as String,
          usd(t['amount_cents']),
          t['id'] as String,
        ],
    ];
    final pdf = q['format'] == 'pdf';
    final bytes = pdf ? statementPdf(rows) : statementCsv(rows);
    return _reply(200, bytes, {
      'content-type': pdf ? 'application/pdf' : 'text/csv',
      'x-statement-sha256': sha256.convert(bytes).toString(),
    });
  }

  http.StreamedResponse _tradesStatement(DemoEngine e, Map<String, String> q) {
    final from = q['from'] ?? '';
    final through = q['through'] ?? '';
    String usd(Object? cents) {
      final value = int.parse(cents as String);
      return '${value < 0 ? '-' : ''}${value.abs() ~/ 100}.${(value.abs() % 100).toString().padLeft(2, '0')}';
    }

    final report = _portfolio(e, {'limit': '100'});
    final items = (report['items'] as List).cast<Json>().where((row) {
      final day = (row['last_contribution_at'] as String).substring(0, 10);
      return (from.isEmpty || day.compareTo(from) >= 0) &&
          (through.isEmpty || day.compareTo(through) <= 0);
    });
    final rows = [
      ['Listing', 'Status', 'Stage', 'Last contribution', 'Invested USD', 'Refunded USD'],
      for (final r in items)
        [
          r['name'] as String,
          r['status'] as String,
          '${r['stage']}',
          r['last_contribution_at'] as String,
          usd(r['contributed_cents']),
          usd(r['refunded_cents']),
        ],
    ];
    final pdf = q['format'] == 'pdf';
    final bytes = pdf ? statementPdf(rows) : statementCsv(rows);
    return _reply(200, bytes, {
      'content-type': pdf ? 'application/pdf' : 'text/csv',
      'x-statement-sha256': sha256.convert(bytes).toString(),
    });
  }

  http.StreamedResponse _returnsStatement(
    DemoEngine e,
    Map<String, String> q,
  ) {
    final from = q['from'] ?? '';
    final through = q['through'] ?? '';
    String usd(Object? cents) {
      final value = int.parse(cents as String);
      return '${value < 0 ? '-' : ''}${value.abs() ~/ 100}.${(value.abs() % 100).toString().padLeft(2, '0')}';
    }

    final report = _returns(e, {'limit': '100'});
    final items = (report['items'] as List).cast<Json>().where((row) {
      final day = (row['posted_at'] as String).substring(0, 10);
      return (from.isEmpty || day.compareTo(from) >= 0) &&
          (through.isEmpty || day.compareTo(through) <= 0);
    });
    final rows = [
      ['Posted at', 'Listing', 'Capital USD', 'Profit/Loss USD', 'Payout USD'],
      for (final r in items)
        [
          r['posted_at'] as String,
          r['listing_id'] as String,
          usd(r['capital_cents']),
          usd(r['profit_loss_cents']),
          usd(r['payout_cents']),
        ],
    ];
    final pdf = q['format'] == 'pdf';
    final bytes = pdf ? statementPdf(rows) : statementCsv(rows);
    return _reply(200, bytes, {
      'content-type': pdf ? 'application/pdf' : 'text/csv',
      'x-statement-sha256': sha256.convert(bytes).toString(),
    });
  }

  Json _topUps(DemoEngine e) => _items(
    [
      for (final t in e.list('topups').reversed)
        {
          'id': t['id'],
          'amount_cents': '${t['amount']}',
          'currency_code': 'USD',
          'status': t['status'],
          'created_at': DemoEngine.iso(t['at'] as int),
          'expires_at': null,
          'credit_journal_id': t['journalId'],
          'reversal_journal_id': null,
          'payment_reference': t['reference'],
        },
    ],
    {
      'hasMore': false,
      'initiationEnabled': true,
      'currency': 'USD',
      'unavailableReason': '',
      'nextCursor': null,
      'instructions': {
        'beneficiaryName': 'Demo only - do not send money',
        'bankName': 'Demo National Bank',
        'accountNumber': 'DEMO-0000-0000',
        'swiftCode': null,
      },
    },
  );

  Json _withdrawals(DemoEngine e, Map<String, String> q) {
    final offset = int.tryParse(q['offset'] ?? '') ?? 0;
    return _items(
      [
        for (final w in e.list('withdrawals').reversed.skip(offset))
          {
            'id': w['id'],
            'amount_cents': '${w['amount']}',
            'status': w['status'],
            'hold_status': w['holdStatus'],
            'bank_name_snapshot': w['bankName'],
            'bank_last_four_snapshot': w['lastFour'],
            'created_at': DemoEngine.iso(w['at'] as int),
            'payout_journal_id': w['journalId'],
            'payout_sent_on': w['paidAt'] == null
                ? null
                : DemoEngine.iso(w['paidAt'] as int).substring(0, 10),
            'payout_confirmed_at': w['paidAt'] == null
                ? null
                : DemoEngine.iso(w['paidAt'] as int),
          },
      ],
      {'hasMore': false},
    );
  }

  Json _withdrawalOptions(DemoEngine e) => <String, dynamic>{
    'requestEnabled': true,
    'maxAmountCents': '$demoWithdrawalLimitCents',
    'hasMoreBanks': false,
    'nextBankCursor': null,
    'banks': [
      for (final b in e.list('banks'))
        if (b['status'] == 'verified' && b['removed'] == false)
          {
            'id': b['id'],
            'bank_name': b['bankName'],
            'account_last_four': b['lastFour'],
            'version': b['version'],
            'is_default': b['isDefault'],
          },
    ],
  };

  Json _banks(DemoEngine e) => _items(
    [
      for (final b in e.list('banks').reversed)
        if (b['removed'] == false)
          {
            'id': b['id'],
            'bankName': b['bankName'],
            'accountHolderName': b['holder'],
            'bankBranch': null,
            'lastFour': b['lastFour'],
            'status': b['status'],
            'decisionReason': null,
            'version': b['version'],
            'isDefault': b['isDefault'],
            'verificationHistory': [
              for (final event
                  in e
                      .list('bankEvents')
                      .reversed
                      .where((event) => event['bankId'] == b['id'])
                      .take(20))
                {
                  'event': event['event'],
                  'recordedAt': DemoEngine.iso(event['at'] as int),
                  'version': event['version'],
                },
            ],
            'verificationHistoryHasMore': false,
          },
    ],
    {'nextCursor': null},
  );

  Json _bankHistory(DemoEngine e) => _items(
    [
      for (final event in e.list('bankEvents').reversed.take(49))
        () {
          final bank = e
              .list('banks')
              .firstWhere((b) => b['id'] == event['bankId']);
          return {
            'id': event['id'],
            'accountId': bank['id'],
            'currentBankName': bank['bankName'],
            'currentLastFour': bank['lastFour'],
            'currentlyActive': bank['removed'] == false,
            'event': event['event'],
            'recordedAt': DemoEngine.iso(event['at'] as int),
            'version': event['version'],
          };
        }(),
    ],
    {'nextCursor': null},
  );

  Json _activity(DemoEngine e) {
    final events =
        <(int, String, String, int?)>[
          for (final t in e.list('txns'))
            (t['at'] as int, t['id'] as String, 'wallet', t['amount'] as int),
          for (final t in e.list('topups'))
            (
              t['at'] as int,
              t['id'] as String,
              'top_up_request',
              t['amount'] as int,
            ),
          for (final w in e.list('withdrawals'))
            (
              w['at'] as int,
              w['id'] as String,
              'withdrawal_request',
              w['amount'] as int,
            ),
          for (final n in e.list('notices'))
            (n['at'] as int, n['id'] as String, 'inbox', null),
        ]..sort(
          (a, b) => a.$1 != b.$1 ? b.$1.compareTo(a.$1) : b.$2.compareTo(a.$2),
        );
    return _items([
      for (final (at, id, kind, amount) in events.take(20))
        {
          'id': id,
          'kind': kind,
          'occurred_at': DemoEngine.iso(at),
          'amount_cents': amount == null ? null : '$amount',
        },
    ]);
  }

  Json _notifications(DemoEngine e, Map<String, String> q) {
    final all = e.list('notices').reversed.toList();
    final before = q['before'];
    final rows = all
        .where(
          (n) =>
              (q['unread'] != 'true' || n['readAt'] == null) &&
              (before == null || (n['id'] as String).compareTo(before) < 0),
        )
        .toList();
    final page = rows.take(50).toList();
    return _items(
      [
        for (final n in page)
          {
            'id': n['id'],
            'created_at': DemoEngine.iso(n['at'] as int),
            'delivered_at': DemoEngine.iso(n['at'] as int),
            'read_at': n['readAt'] == null
                ? null
                : DemoEngine.iso(n['readAt'] as int),
            'notice': n['code'],
            'subject': n['subject'],
          },
      ],
      {
        'nextCursor': rows.length > page.length ? page.last['id'] : null,
        'unreadCount': '${all.where((n) => n['readAt'] == null).length}',
      },
    );
  }

  // ---- commands ----------------------------------------------------------

  Json _command(DemoEngine e, List<String> p, Json body, String? key) {
    int cents() => int.tryParse('${body['amountCents']}') ?? 0;
    return switch (p) {
      ['listings', final id, 'contributions'] => e.contribute(id, cents(), key),
      ['me', 'wallet', 'top-ups'] => e.requestTopUp(cents(), key),
      ['me', 'wallet', 'top-ups', final id, 'proof'] => e.uploadProof(id),
      ['me', 'withdrawals', 'reviewed'] => e.requestWithdrawal(
        '${body['bankAccountId']}',
        body['bankVersion'] as int,
        cents(),
        key,
      ),
      ['me', 'withdrawals', 'outcome'] => switch (e.recorded(key)) {
        final Json first => <String, dynamic>{...first, 'replayed': true},
        null => throw DemoError(404, 'not_found'),
      },
      ['me', 'bank-accounts'] => e.addBank(
        '${body['bankName']}',
        '${body['accountHolderName']}',
        '${body['iban'] ?? body['accountNumber']}',
      ),
      ['me', 'bank-accounts', final id, 'default'] => e.setDefaultBank(
        id,
        body['version'] as int,
      ),
      ['me', 'bank-accounts', final id, 'remove'] => e.removeBank(
        id,
        body['version'] as int,
      ),
      ['me', 'notifications', final id, 'read'] => e.markRead(id),
      // Demo Mode never registers a device; these change nothing.
      ['me', 'push-devices'] ||
      ['me', 'push-devices', 'remove'] ||
      ['me', 'notification-preferences'] => <String, dynamic>{},
      ['me', 'party'] => e.rename(
        '${body['displayName']}',
        body['version'] as int,
      ),
      ['me', 'documents'] => <String, dynamic>{
        'documentVersionId': e.addDocument('${body['documentType']}'),
        'scanStatus': 'clean',
      },
      // The demo investor is already registered and verified.
      ['auth', 'register'] ||
      ['me', 'applications'] ||
      [
        'me',
        'applications',
        _,
        'submit',
      ] => throw DemoError(409, 'demo_already_verified'),
      _ => throw DemoError(404, 'not_found'),
    };
  }
}
