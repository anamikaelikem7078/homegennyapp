import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../common/domain/models/user_role.dart';
import '../../../common/presentation/providers/auth_provider.dart';
import '../../../core/auth/logout_hooks.dart';
import '../../../core/di/injection.dart';
import '../../../core/network/api_service.dart';
import '../../../core/router/app_router.dart';
import '../../../core/utils/logger.dart';
import '../../client/presentation/navigation/client_routes.dart';
import '../../staff/presentation/navigation/staff_routes.dart';
import '../../staff/presentation/providers/staff_providers.dart';
import '../../client/presentation/providers/client_providers.dart';
import '../domain/care_models.dart';
import 'care_providers.dart';
import 'night_check_alarms.dart';

/// `POST /me/device-token` / `DELETE /me/device-token`.
class DeviceTokenApi extends BaseRemoteDataSource {
  DeviceTokenApi(super.dio);

  Future<DeviceTokenResult> register({required String token, required String platform, String? appVersion}) async =>
      DeviceTokenResult.fromJson(await postJson('/me/device-token', data: {
        'token': token,
        'platform': platform,
        'app_version': ?appVersion,
      }));

  Future<void> remove(String token) => deleteJson('/me/device-token', data: {'token': token});
}

final deviceTokenApiProvider = Provider<DeviceTokenApi>((ref) => DeviceTokenApi(ref.watch(dioClientProvider)));

/// ANDROID, IOS or WEB — what the server accepts.
String devicePlatform() {
  if (kIsWeb) return 'WEB';
  return Platform.isIOS ? 'IOS' : 'ANDROID';
}

/// Where a care push opens, by `data.template` and the signed-in role.
/// Returns null when the push has nothing to open.
String? carePushRoute(Map<String, dynamic> data, UserRole? role) {
  final template = '${data['template'] ?? ''}';
  final pid = '${data['placement_id'] ?? ''}';
  final isStaff = role == UserRole.staff;
  final isClient = role == UserRole.client;
  if (isClient) {
    // Weekly / monthly attendance approval. The payload may come flat in
    // `data` or as a JSON string under `data.payload`.
    var payload = data;
    final raw = data['payload'];
    if (raw is String && raw.trim().startsWith('{')) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is Map) payload = {...data, ...Map<String, dynamic>.from(decoded)};
      } catch (_) {}
    } else if (raw is Map) {
      payload = {...data, ...Map<String, dynamic>.from(raw)};
    }
    final approval = ClientRoutes.attendanceApprovalForNotification(template, payload);
    if (approval != null) return approval;
  }
  return switch (template) {
    'CARE_TASK_REMINDER' when isStaff => StaffRoutes.careToday,
    'CARE_PLAN_UPDATED' when isStaff && pid.isNotEmpty => StaffRoutes.carePlan(pid),
    'FOOD_PROFILE_UPDATED' when isStaff => StaffRoutes.careToday,
    'CARE_PLAN_UPDATED' when isClient && pid.isNotEmpty => ClientRoutes.carePlan(pid),
    'FOOD_PROFILE_UPDATED' when isClient => ClientRoutes.foodProfile,
    'CARE_DOSE_MISSED' || 'CARE_TASK_MISSED' || 'CARE_MEAL_NOT_CONSUMED' || 'CARE_DAILY_SUMMARY'
        when isClient && pid.isNotEmpty =>
      ClientRoutes.careHome(pid),
    _ => null,
  };
}

/// Registers this device's FCM token after login (and whenever FCM hands
/// out a new one), removes it on logout, and opens the right screen when a
/// care push is tapped. Does nothing when Firebase is not set up.
class CarePushBinder extends ConsumerStatefulWidget {
  const CarePushBinder({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<CarePushBinder> createState() => _CarePushBinderState();
}

class _CarePushBinderState extends ConsumerState<CarePushBinder> {
  static const _hook = 'device-token';
  final _subs = <StreamSubscription<Object?>>[];
  String? _registered;

  bool get _firebaseReady {
    try {
      return Firebase.apps.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  void initState() {
    super.initState();
    if (!_firebaseReady) {
      _bindNightAlarms();
      return;
    }
    ref.listenManual<AuthState>(authProvider, (_, next) {
      if (next.status == AuthStatus.authenticated) unawaited(_register());
    }, fireImmediately: true);
    final messaging = FirebaseMessaging.instance;
    _subs
      ..add(messaging.onTokenRefresh.listen((t) {
        if (ref.read(authProvider).status == AuthStatus.authenticated) unawaited(_register(token: t));
      }))
      ..add(FirebaseMessaging.onMessageOpenedApp.listen(_open))
      ..add(FirebaseMessaging.onMessage.listen(_foreground));
    NightCheckAlarms.onPushTap = _openData;
    unawaited(messaging.getInitialMessage().then((m) {
      if (m != null) _open(m);
    }).catchError((Object _) {}));
    LogoutHooks.register(_hook, _unregister);
    _bindNightAlarms();
  }

  /// A tapped night-check alarm opens today's checklist.
  void _bindNightAlarms() {
    // Another person may use the phone next: no alarms after logout.
    LogoutHooks.register('night-alarms', () => NightCheckAlarms.sync(const StaffCareToday(date: '')));
    NightCheckAlarms.onTap = () {
      if (!mounted || ref.read(authProvider).user?.role != UserRole.staff) return;
      ref.invalidate(staffCareTodayProvider);
      Future<void>.delayed(const Duration(milliseconds: 400), () {
        if (mounted) ref.read(routerProvider).push(StaffRoutes.careToday);
      });
    };
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    LogoutHooks.unregister(_hook);
    NightCheckAlarms.onTap = null;
    NightCheckAlarms.onPushTap = null;
    LogoutHooks.unregister('night-alarms');
    super.dispose();
  }

  Future<void> _register({String? token}) async {
    try {
      final t = token ?? await ref.read(pushNotificationServiceProvider).getToken();
      if (t == null || t == _registered) return;
      String? version;
      try {
        version = (await PackageInfo.fromPlatform()).version;
      } catch (_) {}
      final result = await ref.read(deviceTokenApiProvider).register(token: t, platform: devicePlatform(), appVersion: version);
      _registered = t;
      AppLogger.i('Device token registered (push ${result.pushEnabled ? 'on' : 'not set up on the server yet'})');
    } catch (e) {
      AppLogger.e('Device token registration failed', e);
    }
  }

  Future<void> _unregister() async {
    final t = _registered ?? ref.read(pushNotificationServiceProvider).cachedToken;
    if (t == null) return;
    await ref.read(deviceTokenApiProvider).remove(t);
    _registered = null;
  }

  /// A push in the foreground: the lists it touches are stale.
  void _refreshCareData() {
    ref
      ..invalidate(staffCareTodayProvider)
      ..invalidate(careDayProvider)
      ..invalidate(careSummaryProvider)
      ..invalidate(staffNotificationsProvider)
      ..invalidate(clientNotificationsProvider);
  }

  /// With the app open Android shows nothing for a push: show it ourselves.
  void _foreground(RemoteMessage message) {
    _refreshCareData();
    final n = message.notification;
    if (n != null) unawaited(NightCheckAlarms.showPush(n.title ?? '', n.body ?? '', message.data));
  }

  void _open(RemoteMessage message) => _openData(message.data);

  void _openData(Map<String, dynamic> data) {
    final role = ref.read(authProvider).user?.role;
    // Opening a reminder counts as "seen": it stops the repeats.
    if (data['template'] == 'CARE_TASK_REMINDER' && role == UserRole.staff) {
      final taskId = '${data['task_id'] ?? ''}';
      if (taskId.isNotEmpty) unawaited(ref.read(careApiProvider).ackTask(taskId));
    }
    // Care pushes open their screen; any other alert opens the alerts list.
    final route = carePushRoute(data, role) ??
        (data['route'] is String ? data['route'] as String : null) ??
        switch (role) {
          UserRole.staff => StaffRoutes.notifications,
          UserRole.client => ClientRoutes.notifications,
          _ => null,
        };
    if (route == null) return;
    _refreshCareData();
    // Let the router finish any start-up redirect first.
    Future<void>.delayed(const Duration(milliseconds: 400), () {
      if (mounted) ref.read(routerProvider).push(route);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
