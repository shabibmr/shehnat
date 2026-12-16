import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/participation/data.dart';

Map<String, dynamic> confirmed() => {
  'collectionStatus': 'partially_paid', 'collectionClosed': false,
  'expectedSaleCents': '9007199254740995',
  'invoiceAmountCents': '9007199254740995',
  'receivedCents': '9007199254740993',
  'approvedShortfallCents': '0', 'outstandingCents': '2',
};

void main() {
  test('collection retains exact cents beyond JavaScript safe integer range', () {
    final c = ShipmentCollection.fromJson(confirmed());
    expect(c.receivedCents, '9007199254740993');
    expect(c.outstandingCents, '2');
    expect(c.label, 'Partially collected');
    expect(c.closed, isFalse);
  });

  test('fully paid and approved shortfall do not independently close collection', () {
    final paid = {...confirmed(), 'collectionStatus': 'fully_paid',
      'receivedCents': '9007199254740995', 'outstandingCents': '0'};
    expect(ShipmentCollection.fromJson(paid).closed, isFalse);
    expect(ShipmentCollection.fromJson({...paid, 'collectionClosed': true}).closed, isTrue);
    final shortfall = {...confirmed(), 'collectionStatus': 'closed_with_shortfall',
      'approvedShortfallCents': '2', 'outstandingCents': '0'};
    expect(ShipmentCollection.fromJson(shortfall).closed, isFalse);
    expect(ShipmentCollection.fromJson({...shortfall, 'collectionClosed': true}).closed, isTrue);
  });

  test('awaiting sale, write-off and omitted collection preserve optional amounts', () {
    final waiting = ShipmentCollection.fromJson({
      'collectionStatus': 'awaiting_sale', 'collectionClosed': false,
    });
    expect(waiting.invoiceAmountCents, isNull);
    expect(waiting.receivedCents, isNull);
    final written = ShipmentCollection.fromJson({
      'collectionStatus': 'written_off', 'collectionClosed': true, 'receivedCents': '0',
    });
    expect(written.receivedCents, '0');
    expect(written.outstandingCents, isNull);
    final historical = ShipmentProgress.fromJson({
      'number': 1, 'name': 'Historical', 'plannedStartDays': 0, 'stage': 1, 'milestones': [],
    });
    expect(historical.collection, isNull);
  });

  test('known waiting and review statuses preserve server closure semantics', () {
    for (final status in ['awaiting_payment', 'shortfall_under_review']) {
      final value = ShipmentCollection.fromJson({
        ...confirmed(), 'collectionStatus': status, 'receivedCents': '0',
        'outstandingCents': '9007199254740995',
      });
      expect(value.status, status);
      expect(value.closed, isFalse);
    }
  });

  test('malformed collection, amounts and contradictory closure fail closed', () {
    for (final bad in <Map<String, dynamic>>[
      {'collectionStatus': 'unknown'}, {'collectionClosed': 'false'},
      {'receivedCents': 9007199254740993}, {'receivedCents': '-1'},
      {'receivedCents': '01'}, {'outstandingCents': '3'},
      {'invoiceAmountCents': null}, {'collectionClosed': true},
      {'collectionStatus': 'fully_paid'}, {'collectionStatus': 'closed_with_shortfall'},
    ]) {
      expect(() => ShipmentCollection.fromJson({...confirmed(), ...bad}), throwsFormatException);
    }
    expect(() => ShipmentCollection.fromJson({
      'collectionStatus': 'written_off', 'collectionClosed': true, 'receivedCents': '1',
    }), throwsFormatException);
    expect(() => ShipmentCollection.fromJson({
      'collectionStatus': 'awaiting_sale', 'collectionClosed': true,
    }), throwsFormatException);
  });
}
