import 'package:intl/intl.dart';

/// Formats numeric amounts as Indian Rupee currency strings (e.g. ₹18,540).
abstract final class CurrencyFormatter {
  static final _inr = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
  static final _inrPaise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

  /// Whole rupees as ₹18,540; an amount with paise keeps them (₹14,556.13),
  /// so the app shows the same figure as the invoice and the slip (WP4.3).
  static String inr(num amount) => (amount * 100).round() % 100 == 0 ? _inr.format(amount) : _inrPaise.format(amount);
}
