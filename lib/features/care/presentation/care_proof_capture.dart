import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../design_system/design_system.dart';
import '../domain/care_models.dart';
import '../domain/exif_time.dart';
import 'care_providers.dart';

/// Proof limits the server applies.
abstract final class ProofLimits {
  static const photoBytes = 2 * 1024 * 1024;
  static const videoBytes = 20 * 1024 * 1024;
  static const videoSeconds = 30;
  static const longSide = 1600;
}

/// Compresses [bytes] to a JPEG at most [ProofLimits.photoBytes], long side
/// 1600 px, stepping the quality down until it fits. Null if it never fits.
Future<Uint8List?> compressProofJpeg(Uint8List bytes) async {
  try {
    for (final quality in const [70, 60, 50, 40]) {
      final out = await FlutterImageCompress.compressWithList(
        bytes,
        minWidth: ProofLimits.longSide,
        minHeight: ProofLimits.longSide,
        quality: quality,
        format: CompressFormat.jpeg,
        keepExif: false,
      );
      if (out.isNotEmpty && out.length <= ProofLimits.photoBytes) return out;
    }
  } catch (e) {
    // The compressor can be missing (e.g. on the web without its script):
    // a JPEG that already fits is still good proof.
    debugPrint('Proof compression unavailable: $e');
    if (isJpeg(bytes) && bytes.length <= ProofLimits.photoBytes) return bytes;
  }
  return null;
}

/// JPEG files start with FF D8 FF.
bool isJpeg(List<int> b) => b.length > 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF;

/// Best-effort device location for a proof photo. Never asks twice and never
/// blocks for long: no location is accepted (the task is flagged).
Future<Position?> proofLocation() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return null;
    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 8)),
    );
  } catch (_) {
    try {
      return await Geolocator.getLastKnownPosition();
    } catch (_) {
      return null;
    }
  }
}

Future<Map<String, dynamic>> _deviceMeta() async {
  String? version;
  try {
    version = (await PackageInfo.fromPlatform()).version;
  } catch (_) {}
  return {
    'os': kIsWeb ? 'web' : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    'app_version': ?version,
  };
}

/// Takes one proof photo (or video) for [task] and uploads it straight
/// away with its tag, capture time and location. Returns the stored file,
/// or null when cancelled or refused (the server's message is shown).
Future<CareFile?> captureTaskProof(
  BuildContext context,
  WidgetRef ref, {
  required String placementId,
  required CareTask task,
  required String tag,
  bool video = false,
}) async {
  final source = await showModalBottomSheet<ImageSource>(
    context: context,
    builder: (c) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ListTile(
            title: Text(video ? 'Record a video (up to 30 s)' : ProofTag.label(tag),
                style: const TextStyle(fontWeight: FontWeight.w800)),
            subtitle: Text(video ? 'One video replaces the photos for this task.' : 'Take it now — photos are checked against the time.'),
          ),
          ListTile(
            leading: Icon(video ? Icons.videocam_rounded : Icons.photo_camera_rounded),
            title: Text(video ? 'Record now' : 'Take a photo'),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded),
            title: const Text('Choose from gallery'),
            subtitle: const Text('Only a photo taken in the last 5 minutes is accepted'),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ],
      ),
    ),
  );
  if (source == null || !context.mounted) return null;

  final picker = ImagePicker();
  final XFile? picked;
  try {
    picked = video
        ? await picker.pickVideo(source: source, maxDuration: const Duration(seconds: ProofLimits.videoSeconds))
        // The original file: its EXIF time is read before compressing.
        : await picker.pickImage(source: source, requestFullMetadata: true);
  } catch (e) {
    if (context.mounted) context.showDsSnackBar('Could not open the camera: $e', type: DsSnackBarType.error);
    return null;
  }
  // When the camera returned the photo — used when it has no EXIF time.
  final returnedAt = DateTime.now();
  if (picked == null || !context.mounted) return null;

  // Photos go up as bytes (no temp file: the web has no file system).
  // Videos stream from their file on phones; on the web they go as bytes.
  String? path;
  Uint8List? bytes;
  DateTime capturedAt = returnedAt;
  if (video) {
    final size = await picked.length();
    if (size > ProofLimits.videoBytes) {
      if (context.mounted) {
        context.showDsSnackBar('The video is over 20 MB — record a shorter one (up to 30 seconds).', type: DsSnackBarType.error);
      }
      return null;
    }
    if (kIsWeb) {
      bytes = await picked.readAsBytes();
    } else {
      path = picked.path;
    }
  } else {
    final original = await picked.readAsBytes();
    capturedAt = exifCaptureTime(original) ?? returnedAt;
    final jpeg = await compressProofJpeg(original);
    if (jpeg == null) {
      if (context.mounted) context.showDsSnackBar('The photo is over 2 MB — compress it before uploading.', type: DsSnackBarType.error);
      return null;
    }
    bytes = jpeg;
  }

  final position = await proofLocation();
  final meta = await _deviceMeta();
  final result = await ref.read(careApiProvider).uploadProof(
        placementId: placementId,
        taskId: task.id,
        tag: tag,
        path: path,
        bytes: bytes,
        capturedAt: capturedAt,
        video: video,
        lat: position?.latitude,
        lng: position?.longitude,
        deviceMeta: meta,
      );
  if (!context.mounted) return null;
  return result.fold(
    onSuccess: (f) {
      context.showDsSnackBar(
        f.flagsAdded.isEmpty ? (video ? 'Video saved' : f.savedMessage) : f.savedMessage,
        type: f.flagsAdded.isEmpty ? DsSnackBarType.success : DsSnackBarType.warning,
      );
      return f;
    },
    // Refused (old photo, wrong time, too big…): ask for a new photo with
    // the server's message as it is.
    onError: (f) {
      context.showDsSnackBar(f.message, type: DsSnackBarType.error);
      return null;
    },
  );
}
