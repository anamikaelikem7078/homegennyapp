import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/exceptions/failures.dart';
import '../../../../core/storage/hive_service.dart';
import '../../../../core/utils/result.dart';
import '../../domain/repositories/staff_repository.dart';

/// A check-in made with no signal (WP4.6, QA R52).
///
/// The time, location and selfie are kept on the phone and sent once the
/// phone is back online, with the time the staff member really checked in.
/// The server keeps that time (within 12 hours, same day) and marks the
/// check-in "sent late" for the RM to review.
class PendingCheckIn {
  const PendingCheckIn({
    required this.recordedAt,
    this.placementId,
    this.latitude,
    this.longitude,
    this.selfiePath,
  });

  final DateTime recordedAt;
  final String? placementId;
  final double? latitude;
  final double? longitude;
  final String? selfiePath;

  Map<String, dynamic> toJson() => {
        'recorded_at': recordedAt.toUtc().toIso8601String(),
        'placement_id': placementId,
        'latitude': latitude,
        'longitude': longitude,
        'selfie_path': selfiePath,
      };

  static PendingCheckIn? fromJson(Map<dynamic, dynamic> j) {
    final at = DateTime.tryParse(j['recorded_at'] as String? ?? '');
    if (at == null) return null;
    return PendingCheckIn(
      recordedAt: at,
      placementId: j['placement_id'] as String?,
      latitude: (j['latitude'] as num?)?.toDouble(),
      longitude: (j['longitude'] as num?)?.toDouble(),
      selfiePath: j['selfie_path'] as String?,
    );
  }
}

/// What happened to a saved check-in when it was sent.
enum OfflineSendResult { nothing, sent, refused, stillOffline }

class OfflineCheckInQueue {
  OfflineCheckInQueue({required StaffRepository repository, required HiveService hive})
      : _repository = repository,
        _hive = hive;

  final StaffRepository _repository;
  final HiveService _hive;
  static const _key = 'offline_checkin';
  static const _refusedKey = 'offline_checkin_refused';
  bool _sending = false;

  /// The saved check-in, if one is waiting.
  PendingCheckIn? get pending {
    final raw = _hive.getSetting<Map<dynamic, dynamic>>(_key);
    return raw == null ? null : PendingCheckIn.fromJson(raw);
  }

  /// Why the server refused the last saved check-in, shown once.
  String? takeRefusal() {
    final why = _hive.getSetting<String>(_refusedKey);
    if (why != null) _hive.deleteSetting(_refusedKey);
    return why;
  }

  /// Keeps the check-in on the phone. The selfie is copied out of the
  /// camera's temporary folder so it survives until it is sent.
  Future<void> save({
    required DateTime recordedAt,
    String? placementId,
    double? latitude,
    double? longitude,
    String? selfiePath,
  }) async {
    String? kept = selfiePath;
    if (selfiePath != null && !kIsWeb) {
      try {
        final dir = await getApplicationSupportDirectory();
        final dest = File('${dir.path}/offline_checkin_selfie${_ext(selfiePath)}');
        kept = (await File(selfiePath).copy(dest.path)).path;
      } catch (e) {
        debugPrint('Offline check-in: could not keep the selfie: $e');
      }
    }
    await _hive.saveSetting(
      _key,
      PendingCheckIn(recordedAt: recordedAt, placementId: placementId, latitude: latitude, longitude: longitude, selfiePath: kept).toJson(),
    );
  }

  /// Sends the saved check-in if there is one. Kept on a network error;
  /// dropped (with the reason kept for the screen) when the server refuses it.
  Future<OfflineSendResult> send() async {
    final p = pending;
    if (p == null || _sending) return OfflineSendResult.nothing;
    _sending = true;
    try {
      final result = await _repository.checkIn(
        latitude: p.latitude,
        longitude: p.longitude,
        placementId: p.placementId,
        selfiePath: p.selfiePath != null && File(p.selfiePath!).existsSync() ? p.selfiePath : null,
        recordedAt: p.recordedAt,
      );
      return await result.fold(
        onSuccess: (_) async {
          await _clear(p);
          return OfflineSendResult.sent;
        },
        onError: (f) async {
          if (f is NetworkFailure) return OfflineSendResult.stillOffline;
          await _hive.saveSetting(_refusedKey, f.message);
          await _clear(p);
          return OfflineSendResult.refused;
        },
      );
    } finally {
      _sending = false;
    }
  }

  Future<void> _clear(PendingCheckIn p) async {
    await _hive.deleteSetting(_key);
    if (p.selfiePath != null && !kIsWeb) {
      try {
        final f = File(p.selfiePath!);
        if (f.existsSync() && f.path.contains('offline_checkin_selfie')) await f.delete();
      } catch (_) {}
    }
  }

  static String _ext(String path) {
    final p = path.toLowerCase();
    if (p.endsWith('.png')) return '.png';
    if (p.endsWith('.webp')) return '.webp';
    return '.jpg';
  }
}

final offlineCheckInQueueProvider = Provider<OfflineCheckInQueue>((ref) => OfflineCheckInQueue(
      repository: ref.watch(staffRepositoryProvider),
      hive: ref.watch(hiveServiceProvider),
    ));
