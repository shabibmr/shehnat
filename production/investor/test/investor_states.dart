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
