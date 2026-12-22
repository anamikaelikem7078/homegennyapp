import 'package:flutter_test/flutter_test.dart';
import 'package:homegennyapp/core/utils/share_document.dart';

// QA R8 / WP1.6: invoice numbers contain "/", which broke saving.
void main() {
  test('invoice number becomes a safe file name', () {
    expect(safeFileName('invoice-QEF-01/202612/0003'), 'invoice-QEF-01-202612-0003');
  });
  test('other unsafe characters and spaces', () {
    expect(safeFileName('payslip-December 2026'), 'payslip-December-2026');
    expect(safeFileName(r'a\b:c*d?e"f<g>h|i'), 'a-b-c-d-e-f-g-h-i');
    expect(safeFileName('//'), 'document');
  });
}
