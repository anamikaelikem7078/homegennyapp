/// Terms & Conditions and Privacy Policy (`/legal/*`) and what the signed-in
/// user still has to agree to (`consent_required`).
///
/// Clients and staff have different Terms (`CLIENT_TERMS` / `STAFF_TERMS`);
/// the Privacy Policy (`PRIVACY`) is the same for both.
library;

import '../../common/domain/models/user_role.dart';

abstract final class LegalDocType {
  static const clientTerms = 'CLIENT_TERMS';
  static const staffTerms = 'STAFF_TERMS';
  static const privacy = 'PRIVACY';

  /// `GET /legal/<slug>` and the app route `/legal/<slug>`.
  static String slug(String type) => switch (type) {
        clientTerms => 'client-terms',
        staffTerms => 'staff-terms',
        _ => 'privacy',
      };

  static String? fromSlug(String slug) => switch (slug) {
        'client-terms' => clientTerms,
        'staff-terms' => staffTerms,
        'privacy' => privacy,
        _ => null,
      };

  /// The Terms of the signed-in app: client app → client Terms, staff app →
  /// staff Terms.
  static String termsFor(UserRole? role) => role == UserRole.staff ? staffTerms : clientTerms;

  /// Title to show before the text has loaded.
  static String fallbackTitle(String type) => switch (type) {
        clientTerms || staffTerms => 'Terms & Conditions',
        _ => 'Privacy Policy',
      };
}

/// One `{ type, version }` entry of `consent_required` / `accept`.
class ConsentItem {
  const ConsentItem({required this.type, required this.version});

  factory ConsentItem.fromJson(Map<String, dynamic> j) => ConsentItem(
        type: '${j['type'] ?? ''}',
        version: (j['version'] is num ? j['version'] as num : num.tryParse('${j['version']}'))?.toInt() ?? 1,
      );

  final String type;
  final int version;

  Map<String, dynamic> toJson() => {'type': type, 'version': version};

  /// Parses a `consent_required` list; anything malformed is skipped.
  static List<ConsentItem> listFrom(Object? raw) => [
        for (final e in (raw is List ? raw : const []))
          if (e is Map && e['type'] != null) ConsentItem.fromJson(Map<String, dynamic>.from(e)),
      ];
}

/// `GET /legal/client-terms|staff-terms|privacy`.
class LegalDocument {
  const LegalDocument({
    required this.type,
    required this.version,
    required this.title,
    this.updatedAt,
    this.bodyMd = '',
    this.bodyHtml = '',
  });

  factory LegalDocument.fromJson(Map<String, dynamic> j) => LegalDocument(
        type: '${j['type'] ?? ''}',
        version: (j['version'] is num ? j['version'] as num : num.tryParse('${j['version']}'))?.toInt() ?? 1,
        title: (j['title'] as String?)?.trim().isNotEmpty == true
            ? (j['title'] as String).trim()
            : LegalDocType.fallbackTitle('${j['type'] ?? ''}'),
        updatedAt: j['updated_at'] as String?,
        bodyMd: j['body_md'] as String? ?? '',
        bodyHtml: j['body_html'] as String? ?? '',
      );

  final String type;
  final int version;
  final String title;

  /// YYYY-MM-DD.
  final String? updatedAt;
  final String bodyMd;
  final String bodyHtml;
}
