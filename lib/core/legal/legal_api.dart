import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../common/domain/models/user_role.dart';
import '../../common/presentation/providers/auth_provider.dart';
import '../config/app_config.dart';
import '../di/injection.dart';
import '../network/api_service.dart';
import 'legal_models.dart';

/// `/legal/*` (public) and `/me/consents`.
class LegalApi extends BaseRemoteDataSource {
  LegalApi(super.dio);

  /// `GET /legal/client-terms|staff-terms|privacy`.
  Future<LegalDocument> document(String type) async =>
      LegalDocument.fromJson(await getJson('/legal/${LegalDocType.slug(type)}'));

  /// `GET /me/consents` → what is still to agree to (empty: nothing).
  Future<List<ConsentItem>> consentRequired() async =>
      ConsentItem.listFrom((await getJson('/me/consents'))['consent_required']);

  /// `POST /me/consents` with the list from `consent_required`. Returns
  /// what is still pending afterwards (normally empty).
  /// 400 `OLD_VERSION` when a newer version was published meanwhile.
  Future<List<ConsentItem>> accept(List<ConsentItem> items) async => ConsentItem.listFrom(
        (await postJson('/me/consents', data: {'accept': [for (final i in items) i.toJson()]}))['consent_required'],
      );
}

final legalApiProvider = Provider<LegalApi>((ref) => LegalApi(ref.watch(dioClientProvider)));

/// The text of one document, by [LegalDocType].
final legalDocumentProvider = FutureProvider.autoDispose.family<LegalDocument, String>(
  (ref, type) => ref.watch(legalApiProvider).document(type),
);

/// What the signed-in client / staff member still has to agree to. Other
/// roles (and dummy mode) have nothing to agree to here.
final consentRequiredProvider = FutureProvider.autoDispose<List<ConsentItem>>((ref) async {
  final role = ref.watch(authProvider.select((s) => s.user?.role));
  if (AppConfig.useDummyApi || (role != UserRole.client && role != UserRole.staff)) return const [];
  return ref.watch(legalApiProvider).consentRequired();
});
