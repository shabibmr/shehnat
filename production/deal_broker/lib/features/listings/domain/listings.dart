typedef ListingJson = Map<String, dynamic>;

String listingUuid(Object? value) {
  if (value is! String || !RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$').hasMatch(value)) {
    throw const FormatException('Invalid identifier');
  }
  return value;
}

String listingText(Object? value, int max) {
  if (value is! String || value.trim().isEmpty || value.trim().length > max) {
    throw const FormatException('Invalid listing field');
  }
  return value.trim();
}

/// Exact cents; never parse a JSON double or estimate authoritative balances.
String formatListingCents(Object? value) {
  if (value is! String || !RegExp(r'^(0|[1-9][0-9]{0,17})$').hasMatch(value)) {
    throw const FormatException('Invalid minor units');
  }
  final cents = BigInt.parse(value);
  final hundred = BigInt.from(100);
  return '${cents ~/ hundred}.${(cents % hundred).toString().padLeft(2, '0')}';
}

final class OwnedListing {
  OwnedListing.fromJson(ListingJson json)
      : id = listingUuid(json['id']),
        reference = listingText(json['listing_number'], 200),
        status = listingText(json['status'], 100),
        version = json['version'] as int,
        name = json['name'] as String?,
        targetCents = json['funding_target_cents'] as String? {
    if (version < 1) throw const FormatException('Invalid listing version');
    if (targetCents != null) formatListingCents(targetCents);
  }
  final String id, reference, status;
  final int version;
  final String? name, targetCents;
  bool get canEdit => status == 'draft';
  bool get needsReopen => status == 'returned';
  String get title => name?.trim().isNotEmpty == true ? name! : reference;
}

final class ListingOption {
  ListingOption.fromJson(ListingJson json)
      : id = listingUuid(json['id']), name = listingText(json['name'], 300);
  final String id, name;
}

final class ListingBasics {
  const ListingBasics({required this.name, required this.categoryId,
    required this.originCountryId, required this.destinationCountryId,
    required this.buyerName, required this.buyerCountryId});
  final String name, categoryId, originCountryId, destinationCountryId, buyerName, buyerCountryId;

  /// Only fields supported by the atomic plan endpoint. Supplier is deliberately
  /// excluded until a broker-writable server contract exists.
  ListingJson toPlanFields(List<ListingOption> countries, List<ListingOption> categories) {
    final countryIds = countries.map((c) => c.id).toSet();
    if (!countryIds.containsAll([originCountryId, destinationCountryId, buyerCountryId]) ||
        originCountryId.toLowerCase() == destinationCountryId.toLowerCase() ||
        !categories.any((c) => c.id == categoryId)) {
      throw const FormatException('Select current category and distinct shipment countries');
    }
    return {
      'name': listingText(name, 200),
      'categoryId': listingUuid(categoryId),
      'originCountryId': listingUuid(originCountryId),
      'destinationCountryId': listingUuid(destinationCountryId),
      'buyerName': listingText(buyerName, 200),
      'buyerCountryId': listingUuid(buyerCountryId),
    };
  }
}

final class ListingsSnapshot {
  ListingsSnapshot(List<OwnedListing> listings, {required this.loadedAt})
      : listings = List.unmodifiable(listings);
  final List<OwnedListing> listings;
  final DateTime loadedAt;
  /// Existing owned-list endpoint is capped at 100 and has no pagination.
  bool get mayBeTruncated => listings.length >= 100;
  Map<String, int> get statusCounts {
    final counts = <String, int>{};
    for (final listing in listings) {
      counts.update(listing.status, (n) => n + 1, ifAbsent: () => 1);
    }
    return counts;
  }

  List<OwnedListing> filter({String query = '', String? status}) {
    final q = query.trim().toLowerCase();
    return listings.where((l) =>
        (status == null || l.status == status) &&
        (l.title.toLowerCase().contains(q) || l.reference.toLowerCase().contains(q))).toList();
  }
}

final class ListingDetail {
  ListingDetail.fromJson(ListingJson json)
      : listing = OwnedListing.fromJson({ ...Map<String,dynamic>.from(json['listing'] as Map),
          if(json['plan'] is Map)'name':json['plan']['name'],
          if(json['plan'] is Map)'funding_target_cents':json['plan']['funding_target_cents'],
        }),
        plan = json['plan'] == null ? null : Map<String, dynamic>.from(json['plan'] as Map),
        parties = List.unmodifiable((json['parties'] as List? ?? const []).map(
          (p) => Map<String, dynamic>.unmodifiable(Map<String, dynamic>.from(p as Map)))),
        totals = json['totals'] == null ? null : Map<String, dynamic>.from(json['totals'] as Map),
        shipments = List.unmodifiable((json['shipments'] as List? ?? const []).map((v)=>Map<String,dynamic>.unmodifiable(v as Map))),
        evidence = List.unmodifiable((json['evidence'] as List? ?? const []).map((v)=>Map<String,dynamic>.unmodifiable(v as Map)));

  final OwnedListing listing;
  final ListingJson? plan, totals;
  final List<ListingJson> parties,shipments,evidence;
}

/// Candidate recovery records are never automatically attributed to a lost request.
List<OwnedListing> draftCandidates(ListingsSnapshot before,ListingsSnapshot after){
  final previous=before.listings.map((l)=>l.id).toSet();
  return after.listings.where((l)=>l.canEdit&&!previous.contains(l.id)).toList(growable:false);
}
final class ListingEditorSnapshot{
  const ListingEditorSnapshot(this.detail,this.countries,this.categories,this.canWrite);
  final ListingDetail detail;
  final List<ListingOption> countries,categories;
  final bool canWrite;
}
final class ListingConflict implements Exception{const ListingConflict();}
