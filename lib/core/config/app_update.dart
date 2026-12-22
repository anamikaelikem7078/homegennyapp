import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Set by the splash version check when this install is below the server's
/// minimum (QA R43 / WP1.11). While set, the router sends every screen to the
/// update screen, also for a signed-in user and for links from alerts.
class AppUpdateBlock {
  const AppUpdateBlock({this.url});

  /// Where the new app is downloaded; null when the server gave no link.
  final String? url;
}

final appUpdateRequiredProvider = StateProvider<AppUpdateBlock?>((ref) => null);
