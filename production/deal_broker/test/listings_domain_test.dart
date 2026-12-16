import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_deal_broker/features/listings/domain/listings.dart';

const id = '11111111-1111-1111-1111-111111111111';
const other = '22222222-2222-2222-2222-222222222222';
OwnedListing row(String status) => OwnedListing.fromJson({
  'id': id, 'listing_number': 'L-001', 'status': status, 'version': 1,
  'name': 'Cardamom', 'funding_target_cents': '123456789012345678',
});
void main() {
  test('exact cents without double conversion', () {
    expect(formatListingCents('123456789012345678'), '1234567890123456.78');
    expect(() => formatListingCents(1.5), throwsFormatException);
  });
  test('only draft is editable and returned requires reopen', () {
    expect(row('draft').canEdit, isTrue);
    expect(row('returned').canEdit, isFalse);
    expect(row('returned').needsReopen, isTrue);
    expect(row('live').canEdit, isFalse);
  });
  test('filters and counts apply to loaded rows', () {
    final snapshot = ListingsSnapshot([row('draft'), row('live')], loadedAt: DateTime.utc(2026));
    expect(snapshot.filter(query: 'CARDAMOM', status: 'draft').length, 1);
    expect(snapshot.filter(query: 'unknown'), isEmpty);
    expect(snapshot.statusCounts, {'draft': 1, 'live': 1});
  });
  test('reject same-country trade and missing master data', () {
    final option = ListingOption.fromJson({'id': id, 'name': 'Example'});
    final destination = ListingOption.fromJson({'id': other, 'name': 'Destination'});
    const invalid = ListingBasics(name: 'Trade', categoryId: id, originCountryId: id,
      destinationCountryId: id, buyerName: 'Buyer', buyerCountryId: other);
    expect(() => invalid.toPlanFields([option, destination], [option]), throwsFormatException);
  });
}
