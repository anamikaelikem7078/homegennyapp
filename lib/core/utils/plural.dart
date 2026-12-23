/// "1 task", "3 tasks" (WP4.5: the app said "1 tasks", "1 dishes", "1 ratings").
String plural(num count, String one, [String? many]) {
  final word = count == 1 ? one : (many ?? '${one}s');
  final shown = count % 1 == 0 ? count.toInt().toString() : count.toString();
  return '$shown $word';
}

/// A server code in words: "NOT_INITIATED" → "Not initiated", "PAID" → "Paid" (WP4.5).
String codeInWords(String code) {
  final s = code.trim().replaceAll('_', ' ').toLowerCase();
  return s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';
}
