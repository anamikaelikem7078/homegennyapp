import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';

import '../../../design_system/design_system.dart';
import '../domain/care_models.dart';
import 'care_providers.dart';

/// "POSITION_CHANGE" → "Position change".
String carePretty(String raw) {
  final s = raw.replaceAll('_', ' ').toLowerCase();
  return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

List<String> careSplit(String text) =>
    [for (final p in text.split(',')) if (p.trim().isNotEmpty) p.trim()];

/// A UTC timestamp as IST "HH:MM".
String careIstTime(DateTime? t) {
  if (t == null) return '';
  final ist = t.toUtc().add(const Duration(hours: 5, minutes: 30));
  return '${ist.hour.toString().padLeft(2, '0')}:${ist.minute.toString().padLeft(2, '0')}';
}

Color careScoreColor(int? score) => switch (scoreBand(score)) {
      ScoreBand.good => AppColors.success,
      ScoreBand.warn => AppColors.warning,
      ScoreBand.bad => AppColors.error,
      ScoreBand.none => AppColors.lightTextSecondary,
    };

(String, Color, IconData) careTaskStatusLook(CareTask t) => switch (t.status) {
      CareTaskStatus.done when t.consumption == 'NOT_CONSUMED' =>
        ('Not eaten', AppColors.warning, Icons.no_meals_rounded),
      CareTaskStatus.done when t.outOfRange => ('Out of range', AppColors.error, Icons.warning_rounded),
      CareTaskStatus.done when t.isLate => ('Done late', AppColors.warning, Icons.check_circle_rounded),
      CareTaskStatus.done => ('Done', AppColors.success, Icons.check_circle_rounded),
      CareTaskStatus.skipped => ('Skipped', AppColors.lightTextSecondary, Icons.remove_circle_rounded),
      CareTaskStatus.missed => ('Missed', AppColors.error, Icons.error_rounded),
      _ => ('Pending', AppColors.primary, Icons.schedule_rounded),
    };

IconData careTaskTypeIcon(String type) => switch (type) {
      'MEDICATION' => Icons.medication_rounded,
      'VITAL' => Icons.monitor_heart_rounded,
      'MEAL' => Icons.restaurant_rounded,
      'NIGHT_CHECK' => Icons.nightlight_round,
      'PATIENT_CHECKIN' => Icons.person_pin_rounded,
      _ => Icons.directions_walk_rounded,
    };

String _mealReason(String r) => switch (r) {
      'NAUSEA' => 'Nausea',
      'REFUSED' => 'Refused',
      'FASTING' => 'Fasting',
      'OTHER' => 'Other',
      _ => r,
    };

/// One checklist row: time, title, reading/skip reason and a status pill;
/// with care proof also the photo window, due-soon highlight, flags, review
/// state and the photo checklist. [actions] (staff buttons) go under it.
/// [neverGive] (the food chart's red items) is shown on meal cards.
class CareTaskTile extends StatelessWidget {
  const CareTaskTile({super.key, required this.task, this.actions, this.neverGive, this.showProofChecklist = false});
  final CareTask task;
  final Widget? actions;
  final String? neverGive;

  /// Staff: which photos are in / still needed.
  final bool showProofChecklist;

  @override
  Widget build(BuildContext context) {
    final t = task;
    final (label, color, icon) = careTaskStatusLook(t);
    final reading = t.reading;
    final instructions = t.target['instructions'];
    final food = t.target['food_relation'];
    final highlight = t.dueSoon && t.isOpen;
    final proof = t.proof;
    final small = GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.lightTextSecondary);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: dsCardDecoration(
        border: t.status == CareTaskStatus.missed
            ? AppColors.error.withValues(alpha: 0.5)
            : highlight
                ? AppColors.warning
                : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 48,
                child: Text(
                  t.time,
                  style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                ),
              ),
              DsIconTile(careTaskTypeIcon(t.type), size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.title,
                      style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w700, color: AppColors.lightTextPrimary),
                    ),
                    if (reading != null)
                      Text(
                        reading,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: t.outOfRange ? AppColors.error : AppColors.success,
                        ),
                      ),
                    if (t.type == 'MEDICATION' && (food is String && food != 'ANY' || instructions is String))
                      Text(
                        [
                          if (food is String && food != 'ANY') '${carePretty(food)} food',
                          if (instructions is String) instructions,
                        ].join(' · '),
                        style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.lightTextSecondary),
                      ),
                    if (t.skipReason != null)
                      Text(
                        'Skipped: ${t.skipReason}',
                        style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.lightTextSecondary),
                      ),
                    if (t.isMeal && t.consumption == 'PARTIAL') Text('Ate part of it', style: small),
                    if (t.notConsumedReason != null) Text('Not eaten: ${_mealReason(t.notConsumedReason!)}', style: small),
                    if (t.notes != null)
                      Text(
                        t.notes!,
                        style: GoogleFonts.plusJakartaSans(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.lightTextSecondary),
                      ),
                    if (t.isOpen && t.windowStart != null && t.windowEnd != null && proof != null && proof.needsPhotos)
                      Text('Photos from ${careIstTime(t.windowStart)} to ${careIstTime(t.windowEnd)}', style: small),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              DsPill(label, color: color, icon: icon),
            ],
          ),
          if (highlight || t.flags.isNotEmpty || t.underReview || t.proofApproved || t.acknowledgedAt != null && t.isOpen) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (highlight) const DsPill('Due in 15 min', color: AppColors.warning, icon: Icons.alarm_rounded),
                if (t.acknowledgedAt != null && t.isOpen) const DsPill('Seen', color: AppColors.primary, icon: Icons.visibility_rounded),
                for (final f in t.flags)
                  if (f != CareFlag.missed || t.status != CareTaskStatus.missed)
                    DsPill(CareFlag.label(f), color: f == CareFlag.late ? AppColors.warning : AppColors.error, icon: Icons.flag_rounded),
                if (t.underReview) const DsPill('Under review', color: AppColors.lightTextSecondary, icon: Icons.fact_check_rounded),
                if (t.proofApproved) const DsPill('Approved', color: AppColors.success, icon: Icons.verified_rounded),
              ],
            ),
          ],
          // The RM's decision on the proof (WP2.3): counted as missed, and why.
          if (t.proofRejected) ...[
            const SizedBox(height: 8),
            DsNote(
              tone: DsNoteTone.danger,
              text: 'Rejected by your RM${t.reviewNote == null || t.reviewNote!.trim().isEmpty ? '' : ': ${t.reviewNote!.trim()}'}. '
                  'This task counts as missed.',
            ),
          ],
          if (neverGive != null && neverGive!.isNotEmpty && t.isMeal) ...[
            const SizedBox(height: 8),
            DsNote(tone: DsNoteTone.danger, text: 'Never give: $neverGive'),
          ],
          if (showProofChecklist && proof != null && proof.needsPhotos && t.isOpen) ...[
            const SizedBox(height: 8),
            CareProofChecklist(proof: proof),
          ],
          if (t.photoFileIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            CarePhotoStrip(fileIds: t.photoFileIds),
          ],
          if (actions != null) ...[const SizedBox(height: 12), actions!],
        ],
      ),
    );
  }
}

/// The task's photos, one chip per required tag: ✓ when uploaded.
class CareProofChecklist extends StatelessWidget {
  const CareProofChecklist({super.key, required this.proof});
  final CareProof proof;

  @override
  Widget build(BuildContext context) {
    // Two MOBILITY = two photos: count each tag through `missing`.
    final missing = [...proof.missing];
    final chips = <Widget>[];
    for (final tag in proof.required) {
      final isMissing = missing.remove(tag);
      chips.add(DsPill(
        ProofTag.label(tag),
        color: isMissing ? AppColors.lightTextSecondary : AppColors.success,
        icon: isMissing ? Icons.photo_camera_outlined : Icons.check_circle_rounded,
      ));
    }
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        ...chips,
        if (proof.videoInstead) const DsPill('or one video', color: AppColors.lightTextSecondary, icon: Icons.videocam_outlined),
      ],
    );
  }
}

/// "Food safety for today": red items (never give), amber items (avoid /
/// limit), texture and diet notes, and the acknowledge button.
class FoodSafetyPanel extends StatelessWidget {
  const FoodSafetyPanel({super.key, required this.chart, this.onAcknowledge, this.busy = false, this.clientName});
  final FoodChart chart;
  final VoidCallback? onAcknowledge;
  final bool busy;
  final String? clientName;

  Widget _group(String title, Color color, IconData icon, List<FoodChartItem> items) => Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(icon, color: color, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: color)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            for (final i in items)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(text: i.item, style: const TextStyle(fontWeight: FontWeight.w800)),
                    if (i.label.isNotEmpty) TextSpan(text: '  ·  ${i.label}'),
                  ]),
                  style: GoogleFonts.plusJakartaSans(fontSize: 14, color: AppColors.lightTextPrimary),
                ),
              ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = chart;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: dsCardDecoration(border: AppColors.error.withValues(alpha: 0.6)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const DsIconTile(Icons.health_and_safety_rounded, color: AppColors.error),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Food safety for today',
                        style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary)),
                    if (clientName != null)
                      Text(clientName!, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary)),
                  ],
                ),
              ),
            ],
          ),
          if (c.red.isNotEmpty) _group('Never give', AppColors.error, Icons.dangerous_rounded, c.red),
          if (c.amber.isNotEmpty) _group('Avoid / limit', AppColors.warning, Icons.warning_amber_rounded, c.amber),
          if (c.red.isEmpty && c.noKnownAllergies)
            const Padding(padding: EdgeInsets.only(top: 12), child: DsNote(text: 'No known allergies.')),
          if (c.texture != null || c.dietType != null || c.medicalDietNotes != null) ...[
            const SizedBox(height: 12),
            DsInfoCard(
              lines: [
                if (c.texture != null) DsInfoLine(Icons.blender_rounded, 'Texture', carePretty(c.texture!)),
                if (c.dietType != null) DsInfoLine(Icons.eco_rounded, 'Diet', carePretty(c.dietType!)),
                if (c.medicalDietNotes != null) DsInfoLine(Icons.notes_rounded, 'Diet notes', c.medicalDietNotes!),
              ],
            ),
          ],
          if (onAcknowledge != null) ...[
            const SizedBox(height: 16),
            DsGradientButton(
              label: 'I have read and understood',
              icon: Icons.done_all_rounded,
              isLoading: busy,
              onPressed: busy ? null : onAcknowledge,
            ),
          ],
        ],
      ),
    );
  }
}

/// The big score number with its colour band.
class CareScoreHero extends StatelessWidget {
  const CareScoreHero({super.key, required this.score, required this.caption, this.subtitle});
  final int? score;
  final String caption;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final color = careScoreColor(score);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: dsCardDecoration(border: color.withValues(alpha: 0.5)),
      child: Row(
        children: [
          Container(
            width: 84,
            height: 84,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.12), border: Border.all(color: color, width: 3)),
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  score == null ? '—' : '$score',
                  style: GoogleFonts.plusJakartaSans(fontSize: 32, fontWeight: FontWeight.w800, color: color),
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(caption, style: GoogleFonts.plusJakartaSans(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary)),
                if (subtitle != null)
                  Text(subtitle!, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One bar per day (oldest left), coloured by band; "—" days are empty.
class CareScoreBars extends StatelessWidget {
  const CareScoreBars({super.key, required this.days});
  final List<CareScoreDay> days;

  static const _d = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final sorted = [...days]..sort((a, b) => a.date.compareTo(b.date));
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 14, 12, 10),
      decoration: dsCardDecoration(),
      child: SizedBox(
        height: 140,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final d in sorted)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      FittedBox(
                        child: Text(d.score == null ? '—' : '${d.score}',
                            style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: careScoreColor(d.score))),
                      ),
                      const SizedBox(height: 4),
                      Flexible(
                        child: FractionallySizedBox(
                          heightFactor: ((d.score ?? 0) / 100).clamp(0.03, 1.0),
                          child: Container(
                            decoration: BoxDecoration(
                              color: d.score == null ? const Color(0xFFE8EBF2) : careScoreColor(d.score).withValues(alpha: d.frozen ? 1 : 0.55),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      FittedBox(
                        child: Text(
                          DateTime.tryParse(d.date) == null ? d.date : _d[DateTime.parse(d.date).weekday - 1],
                          style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.lightTextSecondary),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Small "done / total" summary chips.
class CareSummaryRow extends StatelessWidget {
  const CareSummaryRow({super.key, required this.summary});
  final CareSummary summary;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        DsPill('${s.done}/${s.total} done', color: AppColors.success, icon: Icons.check_rounded),
        if (s.pending > 0) DsPill('${s.pending} pending', icon: Icons.schedule_rounded),
        if (s.missed > 0) DsPill('${s.missed} missed', color: AppColors.error, icon: Icons.error_rounded),
        if (s.skipped > 0) DsPill('${s.skipped} skipped', color: AppColors.lightTextSecondary),
        if (s.outOfRange > 0) DsPill('${s.outOfRange} out of range', color: AppColors.error, icon: Icons.warning_rounded),
      ],
    );
  }
}

/// A care file image, fetched with the Bearer token.
class CareFileImage extends ConsumerWidget {
  const CareFileImage({super.key, required this.fileId, this.size = 72});
  final String fileId;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bytes = ref.watch(careFileBytesProvider(fileId));
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size,
        height: size,
        child: bytes.when(
          loading: () => const ColoredBox(color: Color(0xFFF3F5FA)),
          error: (_, _) => const ColoredBox(
            color: Color(0xFFF3F5FA),
            child: Icon(Icons.broken_image_rounded, color: AppColors.lightTextSecondary),
          ),
          data: (b) => GestureDetector(
            onTap: () => showDialog<void>(
              context: context,
              builder: (_) => Dialog(child: InteractiveViewer(child: Image.memory(b))),
            ),
            child: Image.memory(b, fit: BoxFit.cover),
          ),
        ),
      ),
    );
  }
}

class CarePhotoStrip extends StatelessWidget {
  const CarePhotoStrip({super.key, required this.fileIds, this.onRemove});
  final List<String> fileIds;
  final void Function(String id)? onRemove;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final id in fileIds)
            Stack(
              children: [
                CareFileImage(fileId: id),
                if (onRemove != null)
                  Positioned(
                    top: 2,
                    right: 2,
                    child: GestureDetector(
                      onTap: () => onRemove!(id),
                      child: const CircleAvatar(
                        radius: 11,
                        backgroundColor: Colors.black54,
                        child: Icon(Icons.close_rounded, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
              ],
            ),
        ],
      );
}

/// Takes a photo with the camera and uploads it as [kind]; returns the
/// file id, or null if cancelled/failed (failures are shown).
Future<String?> carePickAndUpload(
  BuildContext context,
  WidgetRef ref, {
  required String placementId,
  String kind = 'PHOTO',
}) async {
  // Camera only (QA R20, WP2.3): a care photo from the gallery could be an
  // old picture, or a screenshot that has nothing to do with the patient.
  // Keep photos well under the 5 MB limit.
  final XFile? picked;
  try {
    picked = await ImagePicker().pickImage(source: ImageSource.camera, maxWidth: 1600, imageQuality: 80);
  } catch (_) {
    if (context.mounted) {
      context.showDsSnackBar('Could not open the camera. Check camera permission and try again.', type: DsSnackBarType.error);
    }
    return null;
  }
  if (picked == null || !context.mounted) return null;
  final result = await ref.read(careApiProvider).uploadFile(
        placementId: placementId,
        kind: kind,
        // Bytes, not the path: on the web there is no file to read from.
        bytes: await picked.readAsBytes(),
        filename: _jpegName(picked.name),
      );
  if (!context.mounted) return null;
  return result.fold(
    onSuccess: (f) => f.id,
    onError: (f) {
      context.showDsSnackBar(f.message, type: DsSnackBarType.error);
      return null;
    },
  );
}

/// The picker resizes to JPEG, but on the web the name can lack an extension
/// (the server needs one to know the type).
String _jpegName(String name) =>
    RegExp(r'\.(jpe?g|png|webp)$', caseSensitive: false).hasMatch(name) ? name : 'photo.jpg';

/// Asks for a required reason; returns null if cancelled.
Future<String?> careAskText(
  BuildContext context, {
  required String title,
  required String label,
  required String hint,
  required String confirmLabel,
}) {
  final controller = TextEditingController();
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: SafeArea(
          top: false,
          child: StatefulBuilder(
            builder: (context, setSheetState) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                ),
                const SizedBox(height: 14),
                DsLabeledField(
                  label: label,
                  controller: controller,
                  icon: Icons.edit_note_rounded,
                  hint: hint,
                  maxLines: 4,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  onChanged: (_) => setSheetState(() {}),
                ),
                const SizedBox(height: 16),
                DsGradientButton(
                  label: confirmLabel,
                  onPressed: controller.text.trim().isEmpty
                      ? null
                      : () => Navigator.of(sheetContext).pop(controller.text.trim()),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// The changes[] lines of a new plan version, highlighted.
class CareChangesList extends StatelessWidget {
  const CareChangesList({super.key, required this.changes});
  final List<CareChange> changes;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final c in changes)
            Container(
              margin: const EdgeInsets.only(top: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7D6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                c.text,
                style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.lightTextPrimary),
              ),
            ),
        ],
      );
}
