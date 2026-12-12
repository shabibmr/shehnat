enum EndpointStatus { live, proposed }

class ApiEndpoint {
  const ApiEndpoint(this.method, this.path, this.status, this.usedBy);

  final String method;
  final String path;
  final EndpointStatus status;
  final String usedBy;
}

/// Investor-app routes on `production/backend`. `proposed` paths are names
/// for this client only. The server does not implement them yet.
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
    '/api/v1/listings/:id',
    EndpointStatus.live,
    'Shipment detail',
  ),
  ApiEndpoint('GET', '/api/v1/me/portfolio', EndpointStatus.live, 'Portfolio'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/portfolio/:listingId',
    EndpointStatus.live,
    'Investment detail',
  ),
  ApiEndpoint('GET','/api/v1/me/kyc/profile',EndpointStatus.live,'KYC, Profile'),
  ApiEndpoint('GET','/api/v1/me/kyc/evidence',EndpointStatus.live,'KYC'),
  ApiEndpoint('GET','/api/v1/me/kyc/legal-documents',EndpointStatus.live,'KYC, Consent'),
  ApiEndpoint('GET','/api/v1/listings/:id/progress',EndpointStatus.live,'Investment detail'),
  ApiEndpoint('GET','/api/v1/me/returns',EndpointStatus.live,'Portfolio'),
  ApiEndpoint('GET','/api/v1/me/withdrawals',EndpointStatus.live,'Withdrawal history'),
  ApiEndpoint('GET','/api/v1/me/withdrawals/options',EndpointStatus.live,'Verified bank options'),
  ApiEndpoint('POST','/api/v1/me/withdrawals/reviewed',EndpointStatus.live,'Reviewed withdrawal'),
  ApiEndpoint('GET', '/api/v1/me/wallet/top-ups', EndpointStatus.live, 'Add funds history'),
  ApiEndpoint(
    'POST',
    '/api/v1/me/wallet/top-ups',
    EndpointStatus.proposed,
    'Add funds',
  ),
  ApiEndpoint(
    'POST',
    '/api/v1/me/withdrawals',
    EndpointStatus.live,
    'Legacy backend command; not called by this client',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/withdrawals/:id',
    EndpointStatus.proposed,
    'Withdraw',
  ),
  ApiEndpoint(
    'GET',
    '/api/v1/me/notifications',
    EndpointStatus.live,
    'Profile',
  ),
  ApiEndpoint('POST','/api/v1/me/notifications/:id/read',EndpointStatus.live,'Notifications'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/bank-accounts',
    EndpointStatus.proposed,
    'Withdraw',
  ),
  ApiEndpoint('GET', '/api/v1/me/equity', EndpointStatus.proposed, 'Equity'),
  ApiEndpoint(
    'GET',
    '/api/v1/me/equity/treasury',
    EndpointStatus.proposed,
    'Treasury profit',
  ),
];
