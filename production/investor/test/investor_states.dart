/// Shared account states for tests. Synthetic values only; no personal data.
/// Each entry is the part of `/me/party` that differs from a verified investor.
const blockedPartyStates = <String, Map<String, Object>>{
  'not started': {'kyc_status': 'not_submitted'},
  'draft': {'kyc_status': 'draft'},
  'under review': {'kyc_status': 'pending'},
  'returned': {'kyc_status': 'returned'},
  'rejected': {'kyc_status': 'rejected'},
  'expired': {'kyc_status': 'expired'},
  'restricted account': {'status': 'suspended'},
};

/// One investment record per state, as changes to `holdingFixture()` plus the
/// posted settlement for it (null when none is posted). There is no late
/// recovery entry: the server has no investor record for it (GAP-038).
const holdingStates =
    <String, ({Map<String, Object> holding, int? profitCents})>{
      'active': (holding: {}, profitCents: null),
      'settled with profit': (
        holding: {'status': 'completed', 'stage': 6},
        profitCents: 202,
      ),
      'settled with loss': (
        holding: {'status': 'completed', 'stage': 6},
        profitCents: -101,
      ),
      'cancelled and refunded': (
        holding: {'status': 'cancelled', 'refunded_cents': '5000'},
        profitCents: null,
      ),
    };

/// Read failures every record screen must recover from.
const failedReads = <String, ({int status, String code})>{
  'unavailable': (status: 503, code: 'unavailable'),
  'not found': (status: 404, code: 'not_found'),
  'access refused': (status: 403, code: 'forbidden'),
};
