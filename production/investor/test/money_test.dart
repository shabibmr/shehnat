import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/money.dart';

void main() {
  test('formats integer cent strings', () {
    expect(usdFromCents('0'), '\$0.00');
    expect(usdFromCents('1'), '\$0.01');
    expect(usdFromCents('1050'), '\$10.50');
    expect(usdFromCents('-250'), '-\$2.50');
  });

  test('rejects non-integers', () {
    expect(() => usdFromCents('10.50'), throwsFormatException);
    expect(() => usdFromCents(''), throwsFormatException);
  });
}
