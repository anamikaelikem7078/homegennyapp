import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdfx/pdfx.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../../design_system/design_system.dart';
import '../../../../care/domain/care_models.dart';
import '../../../../care/presentation/care_providers.dart';
import '../../../../care/presentation/care_widgets.dart';
import '../../navigation/client_routes.dart';

void _backOr(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

String _dayLabel(String ymd) {
  if (ymd == careTodayIst()) return 'Today';
  if (ymd == careYesterdayIst()) return 'Yesterday';
  final d = DateTime.tryParse(ymd);
  if (d == null) return ymd;
  const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  const w = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return '${w[d.weekday - 1]} ${d.day} ${m[d.month - 1]}';
}

String _shift(String ymd, int days) => careYmd(DateTime.parse(ymd).add(Duration(days: days)));

String _auditEvent(String e) => switch (e) {
      'CREATED' => 'Created',
      'REMINDED' => 'Reminded',
      'ACKED' => 'Seen',
      'DONE' => 'Done',
      'SKIPPED' => 'Skipped',
      'MISSED' => 'Missed',
      'FLAGGED' => 'Flagged',
      'REVIEWED' => 'Reviewed',
      'ESCALATED' => 'Escalated',
      'REMOVED' => 'Removed',
      _ => carePretty(e),
    };

(Color, IconData) _auditLook(String e) => switch (e) {
      'DONE' => (AppColors.success, Icons.check_circle_rounded),
      'MISSED' || 'ESCALATED' => (AppColors.error, Icons.error_rounded),
      'FLAGGED' => (AppColors.warning, Icons.flag_rounded),
      'SKIPPED' || 'REMOVED' => (AppColors.lightTextSecondary, Icons.remove_circle_rounded),
      'REVIEWED' => (AppColors.primary, Icons.fact_check_rounded),
      'ACKED' => (AppColors.primary, Icons.visibility_rounded),
      'REMINDED' => (AppColors.primary, Icons.notifications_active_rounded),
      _ => (AppColors.lightTextSecondary, Icons.add_circle_outline_rounded),
    };

/// Previous / next day row; never past today, never before [earliest].
class _DayStepper extends StatelessWidget {
  const _DayStepper({required this.date, required this.onChanged, this.earliest});
  final String date;
  final ValueChanged<String> onChanged;
  final String? earliest;

  @override
  Widget build(BuildContext context) {
    final isToday = date == careTodayIst();
    final atStart = earliest != null && date.compareTo(earliest!) <= 0;
    return Row(
      children: [
        IconButton(
          tooltip: 'Previous day',
          onPressed: atStart ? null : () => onChanged(_shift(date, -1)),
          icon: const Icon(Icons.chevron_left_rounded),
        ),
        Expanded(
          child: TextButton(
            onPressed: () async {
              final now = careNowIst();
              final d = await showDatePicker(
                context: context,
                initialDate: DateTime.parse(date),
                firstDate: earliest == null ? now.subtract(const Duration(days: 365)) : DateTime.parse(earliest!),
                lastDate: DateTime(now.year, now.month, now.day),
              );
              if (d != null) onChanged(careYmd(d));
            },
            child: Text(
              _dayLabel(date),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Next day',
          onPressed: isToday ? null : () => onChanged(_shift(date, 1)),
          icon: const Icon(Icons.chevron_right_rounded),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// On the daily care screen
// ---------------------------------------------------------------------------

/// Red banner for each medicine dose missed on [tasks]' day.
class ClientMissedDoseBanner extends StatelessWidget {
  const ClientMissedDoseBanner({super.key, required this.tasks});
  final List<CareTask> tasks;

  @override
  Widget build(BuildContext context) {
    final missed = [for (final t in tasks) if (t.isMedication && t.status == CareTaskStatus.missed) t];
    if (missed.isEmpty) return const SizedBox.shrink();
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.error, width: 1.4),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.medication_rounded, color: AppColors.error),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final t in missed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text(
                      'Medicine dose missed: ${t.title} at ${t.time}',
                      style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.error),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "Today: 3 of 16 done · 1 with photo proof · 0 missed", the score, then
/// the missed and flagged lists.
class ClientDailySummaryCard extends ConsumerWidget {
  const ClientDailySummaryCard({super.key, required this.placementId, required this.date});
  final String placementId;
  final String date;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(careSummaryProvider((pid: placementId, date: date)));
    final s = async.valueOrNull;
    // Older servers have no summary: show nothing rather than an error.
    if (s == null) return async.isLoading ? const LinearProgressIndicator() : const SizedBox.shrink();
    final small = GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: dsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  s.headline(_dayLabel(date)),
                  style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                ),
              ),
              const SizedBox(width: 10),
              _ScoreChip(score: s.score),
            ],
          ),
          if (s.missedTasks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Missed', style: small.copyWith(fontWeight: FontWeight.w800, color: AppColors.error)),
            for (final t in s.missedTasks) Text('${t.time} · ${t.title}', style: small),
          ],
          if (s.flaggedTasks.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Flagged', style: small.copyWith(fontWeight: FontWeight.w800, color: AppColors.warning)),
            for (final t in s.flaggedTasks)
              Text('${t.time} · ${t.title}${t.flags.isEmpty ? '' : ' — ${t.flags.map(CareFlag.label).join(', ')}'}', style: small),
          ],
        ],
      ),
    );
  }
}

class _ScoreChip extends StatelessWidget {
  const _ScoreChip({required this.score});
  final int? score;

  @override
  Widget build(BuildContext context) {
    final color = careScoreColor(score);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(score == null ? '—' : '$score', style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: color)),
          Text('score', style: GoogleFonts.plusJakartaSans(fontSize: 10.5, color: color)),
        ],
      ),
    );
  }
}

/// Links to the proof screens, for the daily care screen.
class ClientCareProofLinks extends StatelessWidget {
  const ClientCareProofLinks({super.key, required this.placementId});
  final String placementId;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DsListCard(
            icon: Icons.photo_library_rounded,
            title: 'Proof gallery',
            subtitle: 'Photos taken for each task, by date',
            onTap: () => context.push(ClientRoutes.careGallery(placementId)),
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ),
          DsListCard(
            icon: Icons.emoji_events_rounded,
            title: 'Care score',
            subtitle: 'Tasks done with photo proof, last 7 days',
            onTap: () => context.push(ClientRoutes.careScore(placementId)),
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ),
          DsListCard(
            icon: Icons.history_rounded,
            title: 'Audit trail',
            subtitle: 'Every step, and the weekly PDF report',
            onTap: () => context.push(ClientRoutes.careAudit(placementId)),
            trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
          ),
        ],
      );
}

// ---------------------------------------------------------------------------
// Proof gallery
// ---------------------------------------------------------------------------

class ClientProofGalleryScreen extends ConsumerStatefulWidget {
  const ClientProofGalleryScreen({super.key, required this.placementId});
  final String placementId;

  @override
  ConsumerState<ClientProofGalleryScreen> createState() => _ClientProofGalleryScreenState();
}

class _ClientProofGalleryScreenState extends ConsumerState<ClientProofGalleryScreen> {
  late String _date = careTodayIst();

  @override
  Widget build(BuildContext context) {
    final key = (pid: widget.placementId, date: _date);
    final async = ref.watch(careGalleryProvider(key));
    // The last 90 days are available.
    final earliest = careYmd(careNowIst().subtract(const Duration(days: 89)));
    return DsPage(
      title: 'Proof gallery',
      onBack: () => _backOr(context, ClientRoutes.careHome(widget.placementId)),
      onRefresh: () async => ref.invalidate(careGalleryProvider(key)),
      body: [
        _DayStepper(date: _date, earliest: earliest, onChanged: (d) => setState(() => _date = d)),
        const SizedBox(height: 6),
        ...dsAsyncBody(
          async,
          onRetry: () => ref.invalidate(careGalleryProvider(key)),
          builder: (g) {
            final groups = [for (final d in g.days) ...d.groups];
            if (groups.isEmpty) {
              return const [
                DsEmptyBlock(icon: Icons.photo_library_outlined, title: 'No photos', message: 'No proof photos were taken on this day.'),
              ];
            }
            return [
              if (g.limitedFrom != null) DsNote(text: 'Photos are kept for 90 days (from ${_dayLabel(g.limitedFrom!)}).'),
              for (final grp in groups) _GalleryGroupCard(group: grp),
            ];
          },
        ),
      ],
    );
  }
}

class _GalleryGroupCard extends StatelessWidget {
  const _GalleryGroupCard({required this.group});
  final GalleryGroup group;

  @override
  Widget build(BuildContext context) {
    final t = group.task;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: dsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DsIconTile(careTaskTypeIcon(t.type), size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${t.time} · ${t.title}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                ),
              ),
            ],
          ),
          if (t.flags.isNotEmpty || t.reviewStatus != 'NONE') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final f in t.flags) DsPill(CareFlag.label(f), color: AppColors.error, icon: Icons.flag_rounded),
                if (t.reviewStatus == 'PENDING') const DsPill('Under review', color: AppColors.lightTextSecondary),
                if (t.reviewStatus == 'APPROVED') const DsPill('Approved by RM', color: AppColors.success),
                if (t.reviewStatus == 'EXCEPTION') const DsPill('Excused by RM', color: AppColors.lightTextSecondary),
                if (t.reviewStatus == 'ESCALATED') const DsPill('Escalated', color: AppColors.error),
              ],
            ),
          ],
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, c) {
              // 2 photos a row on the smallest phones, up to 4 on wide ones.
              final perRow = c.maxWidth < 300 ? 2 : (c.maxWidth < 480 ? 3 : 4);
              final size = (c.maxWidth - (perRow - 1) * 8) / perRow;
              return Wrap(
                spacing: 8,
                runSpacing: 10,
                children: [for (final f in group.files) SizedBox(width: size, child: _GalleryPhoto(file: f, size: size))],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _GalleryPhoto extends StatelessWidget {
  const _GalleryPhoto({required this.file, required this.size});
  final GalleryFile file;
  final double size;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (file.isVideo)
            Container(
              width: size,
              height: size,
              decoration: BoxDecoration(color: const Color(0xFFF3F5FA), borderRadius: BorderRadius.circular(12)),
              child: const Icon(Icons.videocam_rounded, color: AppColors.lightTextSecondary, size: 32),
            )
          else
            CareFileImage(fileId: file.id, size: size),
          const SizedBox(height: 4),
          Text(
            'Taken ${careIstTime(file.capturedAt)}${file.tag != null ? ' · ${ProofTag.label(file.tag!)}' : ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.lightTextSecondary),
          ),
          if (file.gpsMismatch)
            Text(
              'Location mismatch',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.error),
            ),
        ],
      );
}

// ---------------------------------------------------------------------------
// Score
// ---------------------------------------------------------------------------

class ClientCareScoreScreen extends ConsumerWidget {
  const ClientCareScoreScreen({super.key, required this.placementId});
  final String placementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (pid: placementId, days: 7);
    final async = ref.watch(placementScoreProvider(key));
    return DsPage(
      title: 'Care score',
      subtitle: 'Last 7 days',
      onBack: () => _backOr(context, ClientRoutes.careHome(placementId)),
      onRefresh: () async => ref.invalidate(placementScoreProvider(key)),
      body: dsAsyncBody(
        async,
        onRetry: () => ref.invalidate(placementScoreProvider(key)),
        builder: (s) => [
          CareScoreHero(
            score: s.average,
            caption: 'Tasks done with photo proof',
            subtitle: s.staffName,
          ),
          const SizedBox(height: 12),
          if (s.days.isNotEmpty) CareScoreBars(days: s.days),
          const SizedBox(height: 12),
          for (final d in [...s.days]..sort((a, b) => b.date.compareTo(a.date)))
            DsListCard(
              icon: Icons.calendar_today_rounded,
              iconColor: careScoreColor(d.score),
              title: '${_dayLabel(d.date)} · ${d.score ?? '—'}',
              subtitle: [
                '${d.doneWithProof} with proof of ${d.closed} closed',
                if (d.missed > 0) '${d.missed} missed',
                if (d.skipped > 0) '${d.skipped} skipped',
                if (d.flagged > 0) '${d.flagged} flagged',
                if (!d.frozen) 'still changing',
              ].join(' · '),
            ),
          const SizedBox(height: 6),
          DsNote(
            text: 'Score = tasks done with photo proof ÷ (tasks closed − tasks the RM excused) × 100. '
                'Your RM is alerted when it stays under ${s.escalateBelow}.',
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Audit trail + weekly PDF
// ---------------------------------------------------------------------------

class ClientCareAuditScreen extends ConsumerStatefulWidget {
  const ClientCareAuditScreen({super.key, required this.placementId});
  final String placementId;

  @override
  ConsumerState<ClientCareAuditScreen> createState() => _ClientCareAuditScreenState();
}

class _ClientCareAuditScreenState extends ConsumerState<ClientCareAuditScreen> {
  int _days = 1;
  bool _downloading = false;

  Future<void> _weeklyPdf() async {
    setState(() => _downloading = true);
    final today = careTodayIst();
    final result = await ref.read(careApiProvider).getWeeklyAuditReport(widget.placementId, week: today);
    if (!mounted) return;
    setState(() => _downloading = false);
    result.fold(
      onSuccess: (bytes) {
        final monday = careYmd(careWeekStart(careNowIst()));
        Navigator.of(context).push(MaterialPageRoute<void>(
          builder: (_) => CarePdfViewerScreen(bytes: Uint8List.fromList(bytes), fileName: 'care-audit-$monday.pdf', title: 'Weekly report'),
        ));
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final key = (pid: widget.placementId, days: _days);
    final async = ref.watch(careAuditProvider(key));
    return DsPage(
      title: 'Audit trail',
      onBack: () => _backOr(context, ClientRoutes.careHome(widget.placementId)),
      onRefresh: () async => ref.invalidate(careAuditProvider(key)),
      bottom: DsGradientButton(
        label: 'Download weekly report',
        icon: Icons.picture_as_pdf_rounded,
        isLoading: _downloading,
        onPressed: _downloading ? null : _weeklyPdf,
      ),
      body: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (d, label) in const [(1, 'Today'), (7, '7 days'), (31, '31 days')])
              DsChoiceChip(label: label, selected: _days == d, onTap: () => setState(() => _days = d)),
          ],
        ),
        const SizedBox(height: 12),
        ...dsAsyncBody(
          async,
          onRetry: () => ref.invalidate(careAuditProvider(key)),
          builder: (trail) {
            if (trail.items.isEmpty) {
              return const [DsEmptyBlock(icon: Icons.history_rounded, title: 'Nothing yet', message: 'Steps appear here as the day goes on.')];
            }
            return [for (final i in trail.items) _AuditRow(item: i, showDate: _days > 1)];
          },
        ),
      ],
    );
  }
}

/// "02:42 · Skipped · Sponge bath · Asha Test Nurse — Patient sleeping…".
class _AuditRow extends StatelessWidget {
  const _AuditRow({required this.item, required this.showDate});
  final AuditItem item;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final (color, icon) = _auditLook(i.event);
    final ist = i.at?.toUtc().add(const Duration(hours: 5, minutes: 30));
    final when = [
      if (showDate && ist != null) _dayLabel(careYmd(ist)),
      careIstTime(i.at),
    ].join(' ');
    final line = [
      when,
      _auditEvent(i.event),
      if (i.taskTitle != null) i.taskTitle!,
      if (i.actorText.isNotEmpty) i.actorText,
    ].join(' · ');
    final detail = i.detail;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, color: color, size: 20)),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: line, style: const TextStyle(fontWeight: FontWeight.w700)),
                if (detail != null) TextSpan(text: ' — $detail'),
                if (i.taskRemoved) const TextSpan(text: ' (removed from the plan)'),
              ]),
              style: GoogleFonts.plusJakartaSans(fontSize: 13.5, color: AppColors.lightTextPrimary),
            ),
          ),
        ],
      ),
    );
  }
}

/// A PDF shown in the app, with Share to open it in another app or save it.
class CarePdfViewerScreen extends StatefulWidget {
  const CarePdfViewerScreen({super.key, required this.bytes, required this.fileName, required this.title});
  final Uint8List bytes;
  final String fileName;
  final String title;

  @override
  State<CarePdfViewerScreen> createState() => _CarePdfViewerScreenState();
}

class _CarePdfViewerScreenState extends State<CarePdfViewerScreen> {
  late final _controller = PdfControllerPinch(document: PdfDocument.openData(widget.bytes));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _share() async {
    if (kIsWeb) {
      await SharePlus.instance.share(ShareParams(files: [XFile.fromData(widget.bytes, mimeType: 'application/pdf', name: widget.fileName)]));
      return;
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${widget.fileName}');
    await file.writeAsBytes(widget.bytes, flush: true);
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'application/pdf')], text: widget.title));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [IconButton(tooltip: 'Share or open in another app', onPressed: _share, icon: const Icon(Icons.ios_share_rounded))],
        ),
        body: SafeArea(top: false, child: PdfViewPinch(controller: _controller)),
      );
}
