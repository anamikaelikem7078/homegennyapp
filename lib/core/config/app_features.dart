import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../di/injection.dart';
import '../storage/hive_service.dart';

/// Feature switches sent by the server in `GET /app/version` → `features`
/// (QA_FIX_PLAN.md WP0.2). A screen that is not finished stays hidden until the
/// office turns it on in the admin app settings, with no new app release.
///
/// Anything the server does not say is `true` is OFF, including when the app
/// starts without a network and has never seen the server's answer.
class AppFeatures {
  const AppFeatures(this._on);

  /// Nothing switched on: the safe default.
  static const AppFeatures none = AppFeatures(<String, bool>{});

  static const String storageKey = 'app_features';

  final Map<String, bool> _on;

  bool isOn(String key) => _on[key] == true;

  bool get chat => isOn('chat');
  bool get helpline => isOn('helpline');
  bool get emailSupport => isOn('email_support');
  bool get taxDeclaration => isOn('tax_declaration');
  bool get changePassword => isOn('change_password');
  bool get monthlyAttendance => isOn('monthly_attendance');
  bool get payments => isOn('payments');
  bool get insurance => isOn('insurance');
  bool get suggestMenu => isOn('suggest_menu');
  bool get agreementSign => isOn('agreement_sign');
  bool get biometricLogin => isOn('biometric_login');
  bool get darkTheme => isOn('dark_theme');
  bool get hindi => isOn('hindi');
  bool get replaceStaff => isOn('replace_staff');
  bool get documentReupload => isOn('document_reupload');

  /// Reads the server's `features` object; anything that is not a JSON `true` is off.
  factory AppFeatures.fromJson(Object? json) {
    if (json is! Map) return none;
    return AppFeatures({
      for (final e in json.entries)
        if (e.key is String) e.key as String: e.value == true,
    });
  }

  Map<String, bool> toJson() => Map<String, bool>.from(_on);

  /// The last answer saved on this phone, or [none].
  static AppFeatures loadSaved(HiveService hive) {
    try {
      return AppFeatures.fromJson(hive.getSetting<Object?>(storageKey));
    } catch (_) {
      return none;
    }
  }

  static Future<void> save(HiveService hive, AppFeatures features) =>
      hive.saveSetting(storageKey, features.toJson());
}

/// Current feature switches. Starts from the copy saved on the phone and is
/// replaced by the server's answer during the splash version check.
final appFeaturesProvider = StateProvider<AppFeatures>((ref) {
  return AppFeatures.loadSaved(ref.watch(hiveServiceProvider));
});

/// The switches from any widget, including plain StatelessWidgets. They are
/// loaded at the splash version check, before any screen that uses them.
extension AppFeaturesContext on BuildContext {
  AppFeatures get features => ProviderScope.containerOf(this, listen: false).read(appFeaturesProvider);
}
