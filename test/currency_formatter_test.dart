import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/core/utils/currency_formatter.dart';

void main() {
  test('rupees keep their paise only when there are some (WP4.3)', () {
    expect(CurrencyFormatter.inr(18540), '₹18,540');
    expect(CurrencyFormatter.inr(14556.13), '₹14,556.13');
    expect(CurrencyFormatter.inr(171.86), '₹171.86');
  });
}
