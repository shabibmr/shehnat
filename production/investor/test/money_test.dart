import 'package:flutter_test/flutter_test.dart';
import 'package:shehnat_investor/money.dart';

void main() {
  test('formats integer cent strings', () {
    expect(usdFromCents('0'), '\$0.00');
    expect(usdFromCents('1'), '\$0.01');
    expect(usdFromCents('1050'), '\$10.50');
    expect(usdFromCents('-250'), '-\$2.50');
  });

  test('groups supported English display amounts without losing cents', () {
    expect(usdFromCents('99999'), r'$999.99');
    expect(usdFromCents('100000'), r'$1,000.00');
    expect(usdFromCents('000100001'), r'$1,000.01');
    expect(usdFromCents('-100001'), r'-$1,000.01');
    expect(usdFromCents('9007199254740993'), r'$90,071,992,547,409.93');
    expect(usdAmountFromCents('-9007199254740993'), '-90,071,992,547,409.93');
  });

  test('editable values preserve the original decimal input grammar', () {
    expect(usdEditableAmountFromCents('100001'), '1000.01');
    expect(usdEditableAmountFromCents('9007199254740993'), '90071992547409.93');
    expect(usdEditableAmountFromCents('-250'), '-2.50');
  });

  test('rejects non-integers without manufacturing a zero balance', () {
    for (final invalid in ['', '-', '10.50', '1,000', '+1', ' 1', 'abc']) {
      expect(() => usdFromCents(invalid), throwsFormatException);
      expect(() => usdAmountFromCents(invalid), throwsFormatException);
      expect(() => usdEditableAmountFromCents(invalid), throwsFormatException);
    }
  });
}
