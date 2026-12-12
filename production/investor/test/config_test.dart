import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/config.dart';

void main() {
  const approvedOrigin = 'https://investor.example.com';
  bool productionOrigin(String url, {String approved = approvedOrigin}) =>
      validInvestorApiOrigin(
        url,
        environment: InvestorEnvironment.production,
        debug: false,
        approvedOrigin: approved,
      );

  test('release only accepts the selected public HTTPS origin', () {
    expect(productionOrigin(approvedOrigin), isTrue);
    expect(productionOrigin('https://other.example.com'), isFalse);
    for (final value in [
      '',
      'http://investor.example.com',
      'https://localhost',
      'https://127.0.0.1',
      'https://[::1]',
      'https://investor-api.invalid',
      'https://investor.example.com:443',
      'https://investor.example.com/',
      'https://investor.example.com?x=1',
      'https://user@investor.example.com',
      'https://@investor.example.com',
    ]) {
      expect(productionOrigin(value, approved: value), isFalse, reason: value);
    }
  });

  test('local origin is only available in local debug configurations', () {
    const local = 'http://localhost:8080';
    bool valid(InvestorEnvironment? environment, bool debug) =>
        validInvestorApiOrigin(
          local,
          environment: environment,
          debug: debug,
          approvedOrigin: local,
        );

    expect(valid(InvestorEnvironment.development, true), isTrue);
    expect(valid(InvestorEnvironment.testing, true), isTrue);
    expect(valid(InvestorEnvironment.development, false), isFalse);
    expect(valid(InvestorEnvironment.testing, false), isFalse);
    expect(valid(InvestorEnvironment.staging, true), isFalse);
    expect(valid(null, true), isFalse);
  });
}
