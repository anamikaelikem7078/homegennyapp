import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../../../core/utils/logger.dart';
import '../domain/care_models.dart';

/// One alarm the phone should ring for a night check.
class NightCheckAlarm {
  const NightCheckAlarm({required this.id, required this.taskId, required this.at, required this.time, required this.clientName});
  final int id;
  final String taskId;

  /// When to ring (UTC).
  final DateTime at;

  /// The slot, IST "HH:MM".
  final String time;
  final String clientName;
}

/// Local alarms for tonight's night checks (22:00, 00:00, 02:00, 04:00,
/// 06:00): one per open NIGHT_CHECK task in today's list, ringing
/// [NightCheckAlarms.lead] before its time so the photo lands inside the
/// 15-minute window. Re-synced every time the list loads, so a done task's
/// alarm is cancelled and a new list replaces the old alarms.
abstract final class NightCheckAlarms {
  /// Alarm ids are 7000–7099 so they never clash with other notifications.
  static const _baseId = 7000;
  static const _maxAlarms = 100;
  static const lead = Duration(minutes: 5);
  static const channelId = 'homegenny_night_checks';
  static const payload = 'night_check';

  static final _plugin = FlutterLocalNotificationsPlugin();
  static Future<bool>? _ready;

  /// Called with [payload] when an alarm is tapped.
  static void Function()? onTap;

  /// Called with the push's data when an alert shown by [showPush] is tapped.
  static void Function(Map<String, dynamic> data)? onPushTap;
  static const _pushPrefix = 'push:';
  static const _pushBaseId = 7200;
  static int _pushSeq = 0;

  static Map<String, dynamic>? _pushData(String? p) {
    if (p == null || !p.startsWith(_pushPrefix)) return null;
    try {
      final d = jsonDecode(p.substring(_pushPrefix.length));
      return d is Map ? Map<String, dynamic>.from(d) : null;
    } catch (_) {
      return null;
    }
  }

  /// A push that arrives while the app is open: Android shows nothing for it,
  /// so show it on the alerts channel ourselves (QA R1). Never throws.
  static Future<void> showPush(String title, String body, Map<String, dynamic> data) async {
    if (title.isEmpty && body.isEmpty) return;
    if (!await (_ready ??= _init())) return;
    try {
      await _plugin.show(
        id: _pushBaseId + (_pushSeq++ % 100),
        title: title,
        body: body,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'homegenny_alerts',
            'Care alerts',
            importance: Importance.high,
            priority: Priority.high,
          ),
          iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
        ),
        payload: '$_pushPrefix${jsonEncode(data)}',
      );
    } catch (e) {
      AppLogger.e('Could not show the alert', e);
    }
  }

  /// Which alarms to set for [today] at [now] — pure, so it is unit-tested.
  /// Only open night checks whose ring time is still ahead.
  static List<NightCheckAlarm> plan(StaffCareToday today, DateTime now) {
    final alarms = <NightCheckAlarm>[];
    for (final p in today.placements) {
      for (final t in p.tasks) {
        if (!t.isNightCheck || !t.isOpen || t.status == CareTaskStatus.missed) continue;
        final slot = _slotTime(t);
        if (slot == null) continue;
        final at = slot.subtract(lead);
        if (!at.isAfter(now)) continue;
        alarms.add(NightCheckAlarm(id: 0, taskId: t.id, at: at, time: t.time, clientName: p.clientName));
      }
    }
    alarms.sort((a, b) => a.at.compareTo(b.at));
    return [
      for (final (i, a) in alarms.take(_maxAlarms).indexed)
        NightCheckAlarm(id: _baseId + i, taskId: a.taskId, at: a.at, time: a.time, clientName: a.clientName),
    ];
  }

  /// The slot as UTC: the middle of the proof window when the server sent
  /// one, else the task's IST date + time.
  static DateTime? _slotTime(CareTask t) {
    final s = t.windowStart, e = t.windowEnd;
    if (s != null && e != null) return s.add(e.difference(s) ~/ 2).toUtc();
    final d = DateTime.tryParse(t.date);
    final hm = RegExp(r'^(\d{1,2}):(\d{2})$').firstMatch(t.time);
    if (d == null || hm == null) return null;
    // IST is UTC+05:30.
    return DateTime.utc(d.year, d.month, d.day, int.parse(hm.group(1)!), int.parse(hm.group(2)!))
        .subtract(const Duration(hours: 5, minutes: 30));
  }

  static Future<bool> _init() async {
    if (kIsWeb) return false;
    try {
      tzdata.initializeTimeZones();
      final ok = await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Permission is asked once by Firebase messaging at start-up.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
        onDidReceiveNotificationResponse: (r) {
          if (r.payload == payload) onTap?.call();
          final d = _pushData(r.payload);
          if (d != null) onPushTap?.call(d);
        },
      );
      // An alarm tapped while the app was closed.
      final launch = await _plugin.getNotificationAppLaunchDetails();
      if (launch?.didNotificationLaunchApp == true && launch?.notificationResponse?.payload == payload) {
        scheduleMicrotask(() => onTap?.call());
      }
      final launchPush = launch?.didNotificationLaunchApp == true ? _pushData(launch?.notificationResponse?.payload) : null;
      if (launchPush != null) scheduleMicrotask(() => onPushTap?.call(launchPush));
      return ok ?? true;
    } catch (e) {
      // No plugin (tests, unsupported platform): alarms are simply off.
      AppLogger.e('Night-check alarms unavailable', e);
      return false;
    }
  }

  /// Makes the phone's alarms match [today]: cancels the old ones, sets one
  /// per open night check still ahead. Never throws.
  static Future<void> sync(StaffCareToday today) async {
    if (!await (_ready ??= _init())) return;
    try {
      for (var i = 0; i < _maxAlarms; i++) {
        await _plugin.cancel(id: _baseId + i);
      }
      final alarms = plan(today, DateTime.now().toUtc());
      if (alarms.isEmpty) return;
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      final exact = await android?.canScheduleExactNotifications() ?? true;
      const details = NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          'Night checks',
          channelDescription: 'Alarms for the night checks on your duty',
          importance: Importance.max,
          priority: Priority.high,
          category: AndroidNotificationCategory.alarm,
        ),
        iOS: DarwinNotificationDetails(presentSound: true, interruptionLevel: InterruptionLevel.timeSensitive),
      );
      for (final a in alarms) {
        await _plugin.zonedSchedule(
          id: a.id,
          scheduledDate: tz.TZDateTime.from(a.at, tz.UTC),
          notificationDetails: details,
          androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
          title: 'Night check at ${a.time}',
          body: '${a.clientName}: check on the patient and take the night photo within 15 minutes.',
          payload: payload,
        );
      }
      AppLogger.i('Night-check alarms set: ${alarms.length}${exact ? '' : ' (inexact: exact alarms not allowed)'}');
    } catch (e) {
      AppLogger.e('Night-check alarms could not be set', e);
    }
  }
}
