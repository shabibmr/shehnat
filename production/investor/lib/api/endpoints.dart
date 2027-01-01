enum EndpointStatus { live, proposed }

class ApiEndpoint {
  const ApiEndpoint(this.method, this.path, this.status, this.usedBy);

  final String method;
  final String path;
  final EndpointStatus status;
  final String usedBy;
}

/// Investor-app routes on `production/backend`. `proposed` paths are names
/// for this client only. The server does not implement the proposed deposit command.
const investorEndpoints = <ApiEndpoint>[
  ApiEndpoint(
    'GET',
    '/api/v1/meta/countries',
    EndpointStatus.live,
    'Register, KYC',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/meta/categories',
    EndpointStatus.live,
    'Shipments',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/meta/listing-options',
    EndpointStatus.live,
    'Shipment detail',
  ),
  ApiEndpoint('POST', '/api/v1/auth/register', EndpointStatus.live, 'Register'),
  ApiEndpoint('GET', '/api/v1/me', EndpointStatus.live, 'Session'),
  ApiEndpoint('GET', '/api/v1/me/party', EndpointStatus.live, 'Profile, KYC'),
  ApiEndpoint('PATCH', '/api/v1/me/party', EndpointStatus.live, 'Profile'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/applications',
    EndpointStatus.live,
    'KYC status',
  ),
  ApiEndpoint('POST', '/api/v1/me/applications', EndpointStatus.live, 'KYC'),
  ApiEndpoint(
    'GET',
    '/api/v1/applications/:id/comments',
    EndpointStatus.live,
    'KYC participant review comments',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/applications/:id/submit',
    EndpointStatus.live,
    'KYC',
  ),
  ApiEndpoint('GET', '/api/v1/me/documents', EndpointStatus.live, 'KYC'),
  ApiEndpoint('POST', '/api/v1/me/documents', EndpointStatus.live, 'KYC'),
  ApiEndpoint(
    'GET',
    '/api/v1/listings',
    EndpointStatus.live,
    'Home, Shipments',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/listings/:id/funding',
    EndpointStatus.live,
    'Shipment detail, Invest',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/listings/:id/contributions',
    EndpointStatus.live,
    'Invest',
  ),
  ApiEndpoint('GET', '/api/v1/me/wallet', EndpointStatus.live, 'Wallet'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/wallet/transactions',
    EndpointStatus.live,
    'Wallet',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/wallet/statement',
    EndpointStatus.live,
    'Wallet',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/listings/:id',
    EndpointStatus.live,
    'Shipment detail',
  ),
  ApiEndpoint('GET', '/api/v1/me/portfolio', EndpointStatus.live, 'Portfolio'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/portfolio/statement',
    EndpointStatus.live,
    'Portfolio statement',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/returns/statement',
    EndpointStatus.live,
    'Returns statement',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/portfolio/:listingId',
    EndpointStatus.live,
    'Investment detail',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/auth/registration-eligibility',
    EndpointStatus.live,
    'Sign-in, register',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/kyc/evidence',
    EndpointStatus.live,
    'Recover submitted KYC evidence',
  ),
  ApiEndpoint('GET', '/api/v1/me/kyc/profile', EndpointStatus.live, 'KYC'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/consents',
    EndpointStatus.live,
    'Own legal consent history',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/kyc/legal-documents',
    EndpointStatus.live,
    'KYC legal documents',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/listings/:id/progress',
    EndpointStatus.live,
    'Shipment progress',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/listings/:id/quantities',
    EndpointStatus.live,
    'Shipment detail',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/listings/quantities',
    EndpointStatus.live,
    'Shipments, Home, Portfolio cards',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/returns',
    EndpointStatus.live,
    'Posted returns',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/returns/summary',
    EndpointStatus.live,
    'Posted settlement statement',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/wallet/top-ups',
    EndpointStatus.live,
    'Add funds history',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/wallet/top-ups',
    EndpointStatus.live,
    'Request a transfer reference',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/wallet/top-ups/{id}/proof',
    EndpointStatus.live,
    'Upload transfer proof',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/withdrawals/options/page',
    EndpointStatus.live,
    'Verified bank selection',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/bank-accounts',
    EndpointStatus.live,
    'Own bank accounts',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/bank-accounts',
    EndpointStatus.live,
    'Add bank account',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/bank-accounts/{id}/remove',
    EndpointStatus.live,
    'Remove bank account',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/bank-accounts/history',
    EndpointStatus.live,
    'Bank account history',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/bank-accounts/{id}/default',
    EndpointStatus.live,
    'Default bank account',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/withdrawals/outcome',
    EndpointStatus.live,
    'Recover withdrawal',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/withdrawals',
    EndpointStatus.live,
    'Withdrawal history',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/withdrawals/reviewed',
    EndpointStatus.live,
    'Reviewed withdrawal',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/notifications',
    EndpointStatus.live,
    'Notifications',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/notifications/:id/read',
    EndpointStatus.live,
    'Notifications',
  ),
  ApiEndpoint(
    'PUT',
    '/api/v1/me/push-devices',
    EndpointStatus.live,
    'Notifications',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/push-devices/remove',
    EndpointStatus.live,
    'Notifications',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/notification-preferences',
    EndpointStatus.live,
    'Settings',
  ),
  ApiEndpoint(
    'PUT',
    '/api/v1/me/notification-preferences',
    EndpointStatus.live,
    'Settings',
  ),
  ApiEndpoint('GET', '/api/v1/me/activity', EndpointStatus.live, 'Home'),
  ApiEndpoint('GET', '/api/v1/me/equity', EndpointStatus.live, 'Equity'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/equity/capital',
    EndpointStatus.live,
    'Equity capital',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/equity/treasury',
    EndpointStatus.live,
    'Treasury profit',
  ),
];
