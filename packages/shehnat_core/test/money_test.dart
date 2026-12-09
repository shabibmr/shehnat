import 'package:shehnat_core/shehnat_core.dart';
import 'package:test/test.dart';

void main() {
  test('formats cents as USD', () {
    expect(usd(123456), 'USD 1,234.56');
    expect(usd(5), 'USD 0.05');
    expect(usd(-100000000), '-USD 1,000,000.00');
  });

  test('parses typed dollars into cents', () {
    expect(parseUsd('1,234.5'), 123450);
    expect(parseUsd('10'), 1000);
    expect(parseUsd('1.234'), isNull);
    expect(parseUsd('0'), isNull);
    expect(parseUsd('abc'), isNull);
  });
}
