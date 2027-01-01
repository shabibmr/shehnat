import 'dart:convert';

import 'demo_rules.dart';
import 'settlement.dart';

/// What moved, so only the affected screens reload.
class DemoChanges {
  bool market = false, account = false;
  bool get any => market || account;
}

class DemoError implements Exception {
  DemoError(this.status, this.code);
  final int status;
  final String code;
}

typedef Json = Map<String, dynamic>;

/// The pretend platform. All state is one JSON map, so saving it is one call.
/// Money is integer cents. Time only moves through [advance].
class DemoEngine {
  DemoEngine(this.state);

  factory DemoEngine.fresh(DateTime now, {int seed = 0}) {
    final at = now.millisecondsSinceEpoch;
    final engine = DemoEngine(<String, dynamic>{
      'v': version,
      'rng': (seed == 0 ? at : seed) % 2147483646 + 1,
      'seq': 0,
      'now': at,
      'nextDealAt': at + demoDealInterval.inMilliseconds,
      'displayName': _placeholderName,
      'partyVersion': 1,
      'startedAt': at,
      'wallet': 0,
      'hold': 0,
      'deals': <dynamic>[],
      'txns': <dynamic>[],
      'notices': <dynamic>[],
      'topups': <dynamic>[],
      'withdrawals': <dynamic>[],
      'banks': <dynamic>[],
      'bankEvents': <dynamic>[],
      'documents': <dynamic>[],
      'equity': <dynamic>[],
      'commands': <String, dynamic>{},
    });
    engine._seed(at);
    return engine;
  }

  /// Null when the saved text is missing, damaged or from another version.
  static DemoEngine? restore(String? saved) {
    if (saved == null) return null;
    try {
      final json = jsonDecode(saved);
      return json is Json && json['v'] == version ? DemoEngine(json) : null;
    } on FormatException {
      return null;
    }
  }

  static const version = 3;
  static const _placeholderName = 'Demo Investor';

  /// Shows the signed-in person's own details. [user] holds their `party`,
  /// `profile` and `countries` as the real backend returned them.
  void personalise(Json user) {
    final party = user['party'] as Json;
    final name = party['display_name'] as String;
    final previous = (state['user'] as Json?)?['party'] as Json?;
    // Keep a name the user edited inside the demo.
    final shown = state['displayName'];
    if (previous == null || shown == previous['display_name']) {
      state['displayName'] = name;
    }
    state['user'] = user;
    final full = [
      party['first_name'],
      party['last_name'],
    ].whereType<String>().where((part) => part.isNotEmpty).join(' ');
    // The first bank account is the seeded one.
    final banks = list('banks');
    if (banks.isNotEmpty) banks.first['holder'] = full.isEmpty ? name : full;
  }

  final Json state;
  String encode() => jsonEncode(state);

  int get now => state['now'] as int;
  int get wallet => state['wallet'] as int;
  int get hold => state['hold'] as int;
  List<Json> list(String key) => (state[key] as List).cast<Json>();
  List<Json> get deals => list('deals');

  Json deal(String id) => deals.firstWhere(
    (d) => d['id'] == id,
    orElse: () => throw DemoError(404, 'not_found'),
  );

  /// Time-ordered UUIDs: newer records always have the greater id.
  String newId() {
    final seq = (state['seq'] as int) + 1;
    state['seq'] = seq;
    return '00000000-0000-7000-8000-${seq.toRadixString(16).padLeft(12, '0')}';
  }

  // MINSTD: small enough to stay exact on web, and saved with the state.
  int _random(int min, int max) {
    final next = (state['rng'] as int) * 48271 % 2147483647;
    state['rng'] = next;
    return min + next % (max - min + 1);
  }

  int _stepDelay() => _random(demoStepMinMs, demoStepMaxMs);
  int _dealDelay(Json d) => d['fundedAt'] == null && !invested(d)
      ? _random(demoOpenStepMinMs, demoOpenStepMaxMs)
      : _stepDelay();
  static String iso(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true).toIso8601String();

  // ---- start state -------------------------------------------------------

  void _seed(int at) {
    const day = 86400000;
    _transaction(
      'demo_opening_balance',
      demoOpeningBalanceCents,
      at - 30 * day,
    );
    final bankId = newId();
    list('banks').add(<String, dynamic>{
      'id': bankId,
      'bankName': 'Demo National Bank',
      'holder': _placeholderName,
      'lastFour': '4821',
      'status': 'verified',
      'version': 2,
      'isDefault': true,
      'removed': false,
    });
    _bankEvent(bankId, 'bank_account.add', 1, at - 29 * day);
    _bankEvent(bankId, 'bank_account.verify', 2, at - 28 * day);
    for (final type in ['photo_id', 'proof_of_address']) {
      _document(type, at - 30 * day);
    }
    for (final months in [3, 2, 1]) {
      list('equity').add(<String, dynamic>{
        'id': newId(),
        'amount': 100000 + _random(0, 400) * 100,
        'at': at - months * 30 * day,
        'journalId': newId(),
      });
    }
    _notice('kyc.approved', at - 29 * day);
    for (var i = 0; i < demoStartDeals; i++) {
      final created = _createDeal(at - (demoStartDeals - i) * 60000);
      // Different funding levels, with room left to invest.
      final target = created['target'] as int;
      created['others'] = target * (10 + i * 15) ~/ 100;
      created['nextAt'] = at + _dealDelay(created) + i * 2000;
    }
  }

  void _document(String type, int at) => list('documents')
      .add(<String, dynamic>{
        'id': newId(),
        'type': type,
        'status': 'accepted',
        'at': at,
      });

  String addDocument(String type) {
    _document(type, now);
    return list('documents').last['id'] as String;
  }

  // ---- clock -------------------------------------------------------------

  /// Applies everything due up to [at], in time order.
  DemoChanges advance(DateTime at) {
    final changes = DemoChanges();
    final until = at.millisecondsSinceEpoch;
    if (until <= now) return changes;
    final interval = demoDealInterval.inMilliseconds;
    final earliest = until - (demoMaxCatchUpDeals - 1) * interval;
    if ((state['nextDealAt'] as int) < earliest - interval) {
      state['nextDealAt'] = earliest;
    }
    while (true) {
      var due = state['nextDealAt'] as int;
      void Function() run = () {
        final deal = _createDeal(due);
        _notice('listing.approved', due, deal);
        state['nextDealAt'] = due + interval;
        changes.market = true;
      };
      for (final d in deals) {
        final next = d['nextAt'] as int?;
        if (next != null && next < due) {
          due = next;
          run = () => _stepDeal(d, next, changes);
        }
      }
      for (final key in ['topups', 'withdrawals', 'banks']) {
        for (final record in list(key)) {
          final next = record['nextAt'] as int?;
          if (next != null && next < due) {
            due = next;
            run = () => _stepRequest(key, record, next, changes);
          }
        }
      }
      if (due > until) break;
      state['now'] = due > now ? due : now;
      run();
    }
    state['now'] = until;
    _prune();
    return changes;
  }

  Json _createDeal(int at) {
    final category = _random(0, demoCategories.length - 1);
    final countries = demoCountries.keys.toList();
    final samples = demoFoodLots[category];
    final food = samples[_random(0, samples.length - 1)];
    final origin = food.originIndex;
    final destination =
        (origin + _random(1, countries.length - 1)) % countries.length;
    final goods = food.name;
    final lotCost =
        food.dollarsPerTonne * food.tonnesPerLot + food.handlingDollars;
    final minimumLots = (demoMinShipmentDollars + lotCost - 1) ~/ lotCost;
    final maximumLots = demoMaxShipmentDollars ~/ lotCost;
    final lots = _random(minimumLots, maximumLots);
    final target = lots * lotCost * 100;
    final created = <String, dynamic>{
      'id': newId(),
      'versionId': newId(),
      'name': '$goods to ${demoCountries[countries[destination]]}',
      'categoryId': demoCategories.keys.elementAt(category),
      'originId': countries[origin],
      'destinationId': countries[destination],
      'target': target,
      'demoLotCount': lots,
      'demoTonnesPerLot': food.tonnesPerLot,
      'demoDollarsPerTonne': food.dollarsPerTonne,
      'demoHandlingDollarsPerLot': food.handlingDollars,
      'expectedSale': target * _random(108, 125) ~/ 100,
      'minimum': demoMinimumCents,
      'managerPct': _random(demoBrokerDepositMinPct, demoBrokerDepositMaxPct),
      'poolPct': _random(demoInvestorShareMinPct, demoInvestorShareMaxPct),
      'cycleDays': _random(30, 120),
      'createdAt': at,
      'others': 0,
      'mine': <dynamic>[],
      'stage': 0,
      'status': 'live',
      'milestones': <dynamic>[],
      'fundedAt': null,
      'sale': null,
      'settledAt': null,
      'nextAt':
          at +
          demoOpenStepMinMs +
          _random(0, demoOpenStepMaxMs - demoOpenStepMinMs),
    };
    (state['deals'] as List).add(created);
    return created;
  }

  int managerCapital(Json d) =>
      (d['target'] as int) * (d['managerPct'] as int) ~/ 100;
  int mine(Json d) => (d['mine'] as List).fold(
    0,
    (sum, c) => sum + (c as Json)['amount'] as int,
  );
  int raised(Json d) => managerCapital(d) + (d['others'] as int) + mine(d);
  int remaining(Json d) => (d['target'] as int) - raised(d);
  bool invested(Json d) => (d['mine'] as List).isNotEmpty;

  void _funded(Json d, int at) {
    d['fundedAt'] = at;
    if (invested(d)) _notice('listing.funded', at, d);
  }

  void _stepDeal(Json d, int at, DemoChanges changes) {
    changes.market = true;
    if (d['fundedAt'] == null) {
      final step = (d['target'] as int) * _random(5, 15) ~/ 100;
      final left = remaining(d);
      d['others'] = (d['others'] as int) + (step < left ? step : left);
      if (remaining(d) == 0) _funded(d, at);
      d['nextAt'] = at + _dealDelay(d);
      return;
    }
    d['nextAt'] = at + _stepDelay();
    final stage = (d['stage'] as int) + 1;
    d['stage'] = stage;
    (d['milestones'] as List).add(<String, dynamic>{'stage': stage, 'at': at});
    if (stage == 5) {
      // Above cost even at the low end (108% x 95%), so every deal profits.
      d['sale'] = (d['expectedSale'] as int) * _random(95, 110) ~/ 100;
    }
    if (stage == demoLastStage) {
      _settle(d, at, changes);
    } else if (invested(d)) {
      _notice(switch (stage) {
        1 => 'shipment.start',
        5 => 'proceeds.consumed',
        _ => 'shipment.verify',
      }, at, d);
    }
  }

  Settlement settlementOf(Json d) => settle(
    contributions: [
      Capital('manager', BigInt.from(managerCapital(d))),
      if ((d['others'] as int) > 0)
        Capital('others', BigInt.from(d['others'] as int)),
      for (final c in (d['mine'] as List).cast<Json>())
        Capital(c['id'] as String, BigInt.from(c['amount'] as int)),
    ],
    receipts: BigInt.from(d['sale'] as int),
    paidCost: BigInt.from(d['target'] as int),
    poolPctMillionths: BigInt.from((d['poolPct'] as int) * 10000),
  );

  void _settle(Json d, int at, DemoChanges changes) {
    d['status'] = 'completed';
    d['settledAt'] = at;
    d['nextAt'] = null;
    if (!invested(d)) return;
    final results = {for (final a in settlementOf(d).allocations) a.id: a};
    for (final c in (d['mine'] as List).cast<Json>()) {
      final a = results[c['id']]!;
      c['allocationId'] = newId();
      c['profit'] = a.result.toInt();
      c['payout'] = a.payout.toInt();
      _transaction('settlement_payout', a.payout.toInt(), at);
    }
    _notice('shipment.complete', at, d);
    changes.account = true;
  }

  void _stepRequest(String key, Json record, int at, DemoChanges changes) {
    changes.account = true;
    record['nextAt'] = null;
    switch (key) {
      case 'topups':
        record['status'] = 'credited';
        record['journalId'] = newId();
        _transaction('wallet_top_up', record['amount'] as int, at);
        _notice('wallet.topup_credited', at);
      case 'withdrawals':
        if (record['status'] == 'pending') {
          record['status'] = 'approved';
          record['nextAt'] = at + _stepDelay();
          _notice('withdrawal.approved', at);
        } else {
          record['status'] = 'paid';
          record['holdStatus'] = 'consumed';
          record['journalId'] = newId();
          record['paidAt'] = at;
          state['hold'] = hold - (record['amount'] as int);
          _notice('withdrawal.paid', at);
        }
      case 'banks':
        record['status'] = 'verified';
        record['version'] = (record['version'] as int) + 1;
        _bankEvent(
          record['id'] as String,
          'bank_account.verify',
          record['version'] as int,
          at,
        );
        _notice('account_notice', at);
    }
  }

  void _prune() {
    final spare =
        deals.where((d) => d['status'] == 'completed' && !invested(d)).length -
        demoKeptCompletedDeals;
    if (spare <= 0) return;
    var dropped = 0;
    (state['deals'] as List).removeWhere((d) {
      final drop =
          dropped < spare &&
          (d as Json)['status'] == 'completed' &&
          !invested(d);
      if (drop) dropped++;
      return drop;
    });
  }

  // ---- records -----------------------------------------------------------

  String _transaction(String kind, int amount, int at) {
    final id = newId();
    list('txns').add(<String, dynamic>{
      'id': id,
      'kind': kind,
      'amount': amount,
      'at': at,
    });
    state['wallet'] = wallet + amount;
    return id;
  }

  void _notice(String code, int at, [Json? deal]) {
    final notices = state['notices'] as List;
    notices.add(<String, dynamic>{
      'id': newId(),
      'code': code,
      if (deal != null) 'subject': deal['name'],
      'at': at,
      'readAt': null,
    });
    if (notices.length > demoKeptNotices) notices.removeAt(0);
  }

  void _bankEvent(String bankId, String event, int version, int at) =>
      list('bankEvents').add(<String, dynamic>{
        'id': newId(),
        'bankId': bankId,
        'event': event,
        'version': version,
        'at': at,
      });

  // ---- commands ----------------------------------------------------------

  /// A repeated key returns the first answer; a changed body is a conflict.
  Json _once(String? key, String body, Json Function() run) {
    if (key == null) throw DemoError(400, 'invalid_request');
    final commands = state['commands'] as Json;
    if (commands[key] case final Json first) {
      if (first['body'] != body) throw DemoError(409, 'idempotency_conflict');
      final result = first['result'] as Json;
      return <String, dynamic>{
        ...result,
        if (result.containsKey('replayed')) 'replayed': true,
      };
    }
    final result = run();
    commands[key] = <String, dynamic>{'body': body, 'result': result};
    if (commands.length > 100) commands.remove(commands.keys.first);
    return result;
  }

  Json? recorded(String? key) =>
      ((state['commands'] as Json)[key] as Json?)?['result'] as Json?;

  Json contribute(String dealId, int amount, String? key) =>
      _once(key, '$dealId:$amount', () {
        final d = deal(dealId);
        final left = remaining(d);
        if (d['fundedAt'] != null ||
            amount <= 0 ||
            amount > left ||
            (amount < (d['minimum'] as int) && amount != left)) {
          throw DemoError(409, 'funding_rejected');
        }
        if (amount > wallet) throw DemoError(409, 'insufficient_funds');
        final journal = _transaction('shipment_contribution', -amount, now);
        final id = newId();
        (d['mine'] as List).add(<String, dynamic>{
          'id': id,
          'amount': amount,
          'at': now,
          'journalId': journal,
        });
        if (remaining(d) == 0) _funded(d, now);
        d['nextAt'] = now + _stepDelay();
        return <String, dynamic>{
          'contributionId': id,
          'journalId': journal,
          'replayed': false,
        };
      });

  Json requestTopUp(int amount, String? key) => _once(key, 'topup:$amount', () {
    if (amount <= 0) throw DemoError(400, 'invalid_request');
    final id = newId();
    final reference =
        'SN${(state['seq'] as int).toRadixString(16).toUpperCase().padLeft(16, '0')}';
    list('topups').add(<String, dynamic>{
      'id': id,
      'amount': amount,
      'status': 'pending',
      'reference': reference,
      'at': now,
      'journalId': null,
      'nextAt': null,
    });
    return <String, dynamic>{
      'id': id,
      'status': 'awaiting_proof',
      'amountCents': '$amount',
      'paymentReference': reference,
      'replayed': false,
    };
  });

  Json uploadProof(String id) {
    final request = list('topups').firstWhere(
      (t) => t['id'] == id,
      orElse: () => throw DemoError(404, 'not_found'),
    );
    if (request['status'] != 'pending') {
      throw DemoError(409, 'proof_already_uploaded');
    }
    request['status'] = 'review';
    request['nextAt'] = now + _stepDelay();
    return <String, dynamic>{
      'id': id,
      'status': 'awaiting_review',
      'replayed': false,
    };
  }

  Json _bank(String id) => list('banks').firstWhere(
    (b) => b['id'] == id && b['removed'] == false,
    orElse: () => throw DemoError(404, 'not_found'),
  );

  Json requestWithdrawal(
    String bankId,
    int bankVersion,
    int amount,
    String? key,
  ) => _once(key, 'withdraw:$bankId:$bankVersion:$amount', () {
    // A rejection code, so the app releases its saved request.
    final bank = list('banks')
        .where((b) => b['id'] == bankId && b['removed'] == false)
        .firstOrNull;
    if (bank == null ||
        bank['status'] != 'verified' ||
        bank['version'] != bankVersion ||
        amount <= 0 ||
        amount > wallet ||
        amount > demoWithdrawalLimitCents) {
      throw DemoError(409, 'withdrawal_rejected');
    }
    _transaction('withdrawal_hold', -amount, now);
    state['hold'] = hold + amount;
    final id = newId();
    list('withdrawals').add(<String, dynamic>{
      'id': id,
      'bankId': bankId,
      'bankName': bank['bankName'],
      'lastFour': bank['lastFour'],
      'amount': amount,
      'status': 'pending',
      'holdStatus': 'held',
      'at': now,
      'journalId': null,
      'paidAt': null,
      'nextAt': now + _stepDelay(),
    });
    _notice('withdrawal.pending', now);
    return <String, dynamic>{
      'id': id,
      'status': 'pending',
      'replayed': false,
      'version': 1,
    };
  });

  Json addBank(String bankName, String holder, String number) {
    final digits = number.replaceAll(RegExp('[^A-Za-z0-9]'), '').toUpperCase();
    final id = newId();
    list('banks').add(<String, dynamic>{
      'id': id,
      'bankName': bankName,
      'holder': holder,
      'lastFour': digits.length < 4
          ? digits
          : digits.substring(digits.length - 4),
      'status': 'pending',
      'version': 1,
      'isDefault': false,
      'removed': false,
      'nextAt': now + _stepDelay(),
    });
    _bankEvent(id, 'bank_account.add', 1, now);
    return <String, dynamic>{
      'id': id,
      'status': 'pending',
      'version': 1,
      'replayed': false,
    };
  }

  Json setDefaultBank(String id, int version) {
    final bank = _bank(id);
    if (bank['version'] != version || bank['status'] != 'verified') {
      throw DemoError(409, 'stale_bank_account');
    }
    for (final other in list('banks')) {
      other['isDefault'] = identical(other, bank);
    }
    return <String, dynamic>{
      'id': id,
      'version': version,
      'isDefault': true,
      'replayed': false,
    };
  }

  Json removeBank(String id, int version) {
    final bank = _bank(id);
    if (bank['version'] != version) throw DemoError(409, 'stale_bank_account');
    if (list('withdrawals')
        .any((w) => w['bankId'] == id && w['holdStatus'] == 'held')) {
      throw DemoError(409, 'withdrawal_open');
    }
    bank
      ..['removed'] = true
      ..['isDefault'] = false
      ..['nextAt'] = null
      ..['version'] = version + 1;
    _bankEvent(id, 'bank_account.remove', version + 1, now);
    return <String, dynamic>{'id': id, 'removed': true, 'version': version + 1};
  }

  Json markRead(String id) {
    final notice = list('notices').firstWhere(
      (n) => n['id'] == id,
      orElse: () => throw DemoError(404, 'not_found'),
    );
    notice['readAt'] ??= now;
    return <String, dynamic>{'id': id, 'readAt': iso(notice['readAt'] as int)};
  }

  Json rename(String name, int version) {
    if (version != state['partyVersion'] || name.trim().isEmpty) {
      throw DemoError(409, 'stale_party');
    }
    state['displayName'] = name.trim();
    state['partyVersion'] = version + 1;
    return <String, dynamic>{
      'id': '00000000-0000-7000-b000-000000000001',
      'display_name': name.trim(),
      'version': version + 1,
    };
  }
}
