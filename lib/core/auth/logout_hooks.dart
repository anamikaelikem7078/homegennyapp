import 'dart:async';

import '../utils/logger.dart';

/// Work that must run while the session is still valid, just before logout
/// (e.g. `DELETE /me/device-token`). Dependency-free for the same reason as
/// `SessionEventBus`: the auth provider sits underneath the services that
/// register here.
abstract final class LogoutHooks {
  static final _hooks = <String, Future<void> Function()>{};

  /// Registers (or replaces) the hook named [name].
  static void register(String name, Future<void> Function() hook) => _hooks[name] = hook;

  static void unregister(String name) => _hooks.remove(name);

  /// Runs every hook; a slow or failing hook never blocks logout.
  static Future<void> run({Duration timeout = const Duration(seconds: 4)}) async {
    await Future.wait([
      for (final MapEntry(key: name, value: hook) in _hooks.entries)
        hook().timeout(timeout).catchError((Object e) {
          AppLogger.e('Logout hook "$name" failed', e);
        }),
    ]);
  }
}
