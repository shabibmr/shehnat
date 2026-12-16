import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/models/records.dart';

void main() {
  test('reads the account and keeps party fields apart', () {
    final account = Account.fromJson({
      'id': 'user-1',
      'accountType': 'customer',
      'partyId': null,
      'permissions': ['profile.own'],
    });
    expect(account.partyId, isNull);
    expect(account.permissions, ['profile.own']);

    final party = Party.fromJson({
      'id': 'party-1',
      'first_name': 'Amina',
      'last_name': null,
      'display_name': 'Amina',
      'preferred_language': 'en',
      'status': 'pending',
      'kyc_status': 'not_started',
      'version': 3,
    });
    expect(party.status, 'pending');
    expect(party.kycStatus, 'not_started');
    expect(party.version, 3);
    expect(party.lastName, isNull);
  });

  test('reads a KYC application and a document', () {
    final applications = KycApplication.listFromJson({
      'items': [
        {
          'id': 'app-1',
          'application_type': 'identity_kyc',
          'status': 'submitted',
          'current_revision': 1,
          'version': 2,
        },
      ],
    });
    expect(applications.single.status, 'submitted');

    final documents = PartyDocument.listFromJson({
      'items': [
        {
          'id': 'doc-1',
          'document_type': 'photo_id',
          'status': 'pending_scan',
          'created_at': '2026-12-10T00:00:00.000Z',
        },
      ],
    });
    expect(documents.single.documentType, 'photo_id');
  });

  test('reads a live listing and its funding progress in cent strings', () {
    final listings = ListingSummary.listFromJson({
      'items': [
        {
          'id': 'listing-1',
          'name': 'Cardamom',
          'category_id': 'cat-1',
          'origin_country_id': 'IN',
          'destination_country_id': 'AE',
          'funding_target_cents': '2500000',
          'expected_sale_cents': '3000000',
          'minimum_investment_cents': '10000',
          'manager_capital_pct': '20.00',
          'investor_profit_pct': '70.00',
          'cycle_days': 45,
          'stage': 2,
        },
      ],
    });
    final listing = listings.single;
    expect(listing.fundingTargetCents, '2500000');
    expect(listing.stage, 2);
    expect(listing.investorProfitPct, '70.00');

    final funding = FundingProgress.fromJson({
      'id': 'listing-1',
      'status': 'live',
      'target_cents': '2500000',
      'raised_cents': '1000000',
      'remaining_cents': '1500000',
      'manager_deposit_cents': '500000',
    });
    expect(funding.remainingCents, '1500000');
  });

  test('shareholder disclosures are anonymous, exact and consistent', () {
    final fields = <String, dynamic>{
      'shareholder_listing': true,
      'deposit_waived': true,
      'stand_in_cents': '20000',
      'stand_in_bps': 2000,
      'shareholder_share_bps': 7500,
      'reserve_share_bps': 2500,
      'buyer_party_id': 'private-party',
      'waiver_authorized_by': 'private-staff',
    };
    final terms = ShareholderDisclosure.fromJson(fields);
    expect(terms.isShareholderListing, isTrue);
    expect(terms.depositWaived, isTrue);
    expect(terms.standInCents, '20000');
    expect(terms.standInBps, 2000);
    expect(terms.shareholderShareBps, 7500);
    expect(terms.reserveShareBps, 2500);
    expect(ShareholderDisclosure.fromJson({}).isShareholderListing, isFalse);
    expect(() => ShareholderDisclosure.fromJson({...fields, 'stand_in_cents': 20000}), throwsFormatException);
    expect(() => ShareholderDisclosure.fromJson({...fields, 'reserve_share_bps': 2000}), throwsFormatException);
    expect(() => ShareholderDisclosure.fromJson({...fields, 'shareholder_listing': false}), throwsFormatException);
    expect(() => ShareholderDisclosure.fromJson({...fields, 'stand_in_cents': null}), throwsFormatException);
  });

  test('reads the wallet and one transaction line', () {
    final wallet = WalletSnapshot.fromJson({
      'currency': 'USD',
      'walletBalanceCents': '1050',
      'withdrawalHoldCents': '0',
      'complianceHoldCents': '0',
      'withdrawalRestricted': false,
      'financialExecutionEnabled': false,
    });
    expect(wallet.walletBalanceCents, '1050');
    expect(wallet.financialExecutionEnabled, isFalse);

    final page = WalletTransactions.fromJson({
      'items': [
        {
          'id': 'txn-1',
          'kind': 'wallet_credit',
          'posted_at': '2026-12-10T00:00:00.000Z',
          'amount_cents': '-250',
          'account_kind': 'wallet',
        },
      ],
      'nextCursor': null,
    });
    expect(page.items.single.amountCents, '-250');
    expect(page.nextCursor, isNull);
  });

  test('wallet rejects unsupported currency and negative balances or holds', () {
    final valid = <String, dynamic>{
      'currency': 'USD',
      'walletBalanceCents': '9007199254740993',
      'withdrawalHoldCents': '100',
      'complianceHoldCents': '0',
      'withdrawalRestricted': false,
      'financialExecutionEnabled': false,
    };
    expect(WalletSnapshot.fromJson(valid).walletBalanceCents, '9007199254740993');
    expect(() => WalletSnapshot.fromJson({...valid, 'currency': 'EUR'}),
        throwsFormatException);
    for (final field in ['walletBalanceCents', 'withdrawalHoldCents', 'complianceHoldCents']) {
      expect(() => WalletSnapshot.fromJson({...valid, field: '-1'}),
          throwsFormatException, reason: field);
    }
    expect(WalletSnapshot.fromJson({...valid, 'walletBalanceCents': '0'})
        .walletBalanceCents, '0');
  });

  test('rejects a cent amount sent as a JSON number', () {
    expect(
      () => WalletSnapshot.fromJson({
        'currency': 'USD',
        'walletBalanceCents': 1050,
        'withdrawalHoldCents': '0',
        'complianceHoldCents': '0',
        'withdrawalRestricted': false,
        'financialExecutionEnabled': false,
      }),
      throwsFormatException,
    );
  });
}
