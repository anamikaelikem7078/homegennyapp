import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../design_system/design_system.dart';
import '../../../../care/domain/care_models.dart';
import '../../../../care/presentation/care_proof_capture.dart';
import '../../../../care/presentation/care_providers.dart';
import '../../../../care/presentation/care_widgets.dart';
import '../../navigation/staff_routes.dart';
import '../../providers/staff_providers.dart';

void _backOrHome(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(StaffRoutes.home);
  }
}

/// "Mark as read" on the active care plan (a CARE_PLAN client update).
Future<bool> _markPlanRead(BuildContext context, WidgetRef ref, String planId) async {
  final result = await ref.read(careApiProvider).acknowledgeUpdate('CARE_PLAN', planId);
  if (!context.mounted) return false;
  return result.fold(
    onSuccess: (_) {
      context.showDsSnackBar('Marked as read — the family can see it', type: DsSnackBarType.success);
      invalidateAfterAck(ref);
      return true;
    },
    onError: (f) {
      context.showDsSnackBar(f.message, type: DsSnackBarType.error);
      return false;
    },
  );
}

// ---------------------------------------------------------------------------
// Home card
// ---------------------------------------------------------------------------

/// "Today's care" on the staff home screen — only for caretakers with an
/// active care placement.
class StaffCareHomeCard extends ConsumerWidget {
  const StaffCareHomeCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(staffCareTodayProvider).valueOrNull;
    if (today == null || today.placements.isEmpty) return const SizedBox.shrink();
    final unread = today.placements.where((p) => p.hasPlan && !p.planAcknowledged).length;
    final done = today.placements.fold<int>(0, (s, p) => s + p.summary.done);
    final total = today.placements.fold<int>(0, (s, p) => s + p.summary.total);
    final missed = today.placements.fold<int>(0, (s, p) => s + p.summary.missed);
    final foodAck = today.placements.any((p) => p.needsFoodAck);
    final dueSoon = today.placements.expand((p) => p.tasks).where((t) => t.dueSoon && t.isOpen).length;

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: DsListCard(
        icon: unread > 0
            ? Icons.mark_email_unread_rounded
            : foodAck
                ? Icons.health_and_safety_rounded
                : Icons.checklist_rounded,
        iconColor: unread > 0 || missed > 0 || foodAck ? AppColors.error : AppColors.success,
        title: 'Today\'s care checklist',
        subtitle: unread > 0
            ? 'The care plan has changed — please read it first'
            : foodAck
                ? 'Read today\'s food chart first'
                : [
                    '$done of $total done',
                    if (missed > 0) '$missed missed',
                    if (dueSoon > 0) '$dueSoon due soon',
                  ].join(' · '),
        margin: EdgeInsets.zero,
        onTap: () => context.push(StaffRoutes.careToday),
        trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Today checklist
// ---------------------------------------------------------------------------

class StaffCareTodayScreen extends ConsumerWidget {
  const StaffCareTodayScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(staffCareTodayProvider);
    return DsPage(
      title: 'Today\'s care',
      onBack: () => _backOrHome(context),
      onRefresh: () async => ref.invalidate(staffCareTodayProvider),
      body: dsAsyncBody(
        async,
        onRetry: () => ref.invalidate(staffCareTodayProvider),
        builder: (today) {
          if (today.placements.isEmpty) {
            return const [
              DsEmptyBlock(
                icon: Icons.checklist_rounded,
                title: 'No care checklist',
                message: 'When you are working at a home with a care plan, your daily list shows here.',
              ),
            ];
          }
          return [
            DsListCard(
              icon: Icons.emoji_events_rounded,
              title: 'My score',
              subtitle: 'Tasks done with photo proof, last 7 days',
              onTap: () => context.push(StaffRoutes.careScore),
              trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
            ),
            const SizedBox(height: 12),
            for (final p in today.placements) _PlacementChecklist(placement: p, multiple: today.placements.length > 1),
          ];
        },
      ),
    );
  }
}

class _PlacementChecklist extends ConsumerStatefulWidget {
  const _PlacementChecklist({required this.placement, required this.multiple});
  final StaffCarePlacement placement;
  final bool multiple;

  @override
  ConsumerState<_PlacementChecklist> createState() => _PlacementChecklistState();
}

class _PlacementChecklistState extends ConsumerState<_PlacementChecklist> {
  /// Staff can fill today or yesterday only.
  bool _yesterday = false;
  String? _busyTask;
  bool _acking = false;

  /// Each action returns the whole task: shown at once, before the refresh.
  final Map<String, CareTask> _updated = {};

  /// Tasks with a video uploaded where one may replace the photos.
  final Set<String> _videoDone = {};

  @override
  void didUpdateWidget(covariant _PlacementChecklist old) {
    super.didUpdateWidget(old);
    // Fresh data from the server replaces the local copies.
    if (old.placement != widget.placement) _updated.clear();
  }

  void _refresh() {
    ref.invalidate(staffCareTodayProvider);
    ref.invalidate(careDayProvider);
  }

  void _show(CareTask t) => setState(() => _updated[t.id] = t);

  Future<void> _ackFoodChart(FoodChart chart) async {
    setState(() => _acking = true);
    final result = await ref.read(careApiProvider).allergyAck(placementId: widget.placement.placementId, profileVersion: chart.version);
    if (!mounted) return;
    setState(() => _acking = false);
    result.fold(
      onSuccess: (_) {
        HapticFeedback.mediumImpact();
        context.showDsSnackBar('Thank you — food chart acknowledged for today', type: DsSnackBarType.success);
        _refresh();
      },
      onError: (f) {
        // 409: the family changed the profile meanwhile — reload and show it again.
        context.showDsSnackBar(f.message, type: f.code == '409' ? DsSnackBarType.warning : DsSnackBarType.error);
        if (f.code == '409') _refresh();
      },
    );
  }

  Future<void> _photo(CareTask t, String tag, {bool video = false}) async {
    setState(() => _busyTask = t.id);
    final file = await captureTaskProof(context, ref, placementId: widget.placement.placementId, task: t, tag: tag, video: video);
    if (!mounted) return;
    setState(() {
      _busyTask = null;
      if (file != null && video) _videoDone.add(t.id);
    });
    if (file != null) _refresh();
  }

  Future<void> _seen(CareTask t) async {
    setState(() => _busyTask = t.id);
    final result = await ref.read(careApiProvider).ackTask(t.id);
    if (!mounted) return;
    setState(() => _busyTask = null);
    result.fold(
      onSuccess: _show,
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  Future<void> _notEaten(CareTask t) async {
    final r = await showModalBottomSheet<({String reason, String? notes})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _NotEatenSheet(),
    );
    if (r == null || !mounted) return;
    setState(() => _busyTask = t.id);
    final result = await ref.read(careApiProvider).mealNotConsumed(t.id, reason: r.reason, notes: r.notes);
    if (!mounted) return;
    setState(() => _busyTask = null);
    result.fold(
      onSuccess: (task) {
        _show(task);
        context.showDsSnackBar('Saved — the family has been told', type: DsSnackBarType.success);
        _refresh();
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  Future<void> _doneWithoutPhoto(CareTask t) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Mark done without the photo?'),
        content: const Text(
          'The task is saved as "Photo missing" and your RM will check it. It counts against your score until the RM approves it.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Mark done')),
        ],
      ),
    );
    if (ok == true && mounted) await _done(t);
  }

  Future<void> _done(CareTask t) async {
    Map<String, dynamic>? value;
    String? notes;
    String? consumption;
    if (t.isMeal) {
      final c = await showModalBottomSheet<({String consumption, String? notes})>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _MealDoneSheet(task: t),
      );
      if (c == null) return;
      consumption = c.consumption;
      notes = c.notes;
    }
    if (t.isVital && mounted) {
      final r = await showModalBottomSheet<_Reading>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => _ReadingSheet(task: t),
      );
      if (r == null) return;
      value = r.value;
      notes = r.notes;
    }
    if (!mounted) return;
    setState(() => _busyTask = t.id);
    final result = await ref.read(careApiProvider).markTaskDone(t.id, value: value, notes: notes, consumption: consumption);
    if (!mounted) return;
    setState(() => _busyTask = null);
    result.fold(
      onSuccess: (done) {
        HapticFeedback.mediumImpact();
        _show(done);
        final partial = done.flags.contains(CareFlag.partialProof);
        context.showDsSnackBar(
          done.outOfRange
              ? 'Saved. This reading is outside the safe range — the family and RM have been told.'
              : partial
                  ? 'Done — saved without all the photos; your RM will check it.'
                  : done.flags.contains(CareFlag.late)
                      ? 'Done (late)'
                      : 'Done',
          type: done.outOfRange || partial ? DsSnackBarType.warning : DsSnackBarType.success,
        );
        _refresh();
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  Future<void> _skip(CareTask t) async {
    final reason = await careAskText(
      context,
      title: 'Why was it skipped?',
      label: 'Reason',
      hint: 'The family sees this',
      confirmLabel: 'Skip',
    );
    if (reason == null || !mounted) return;
    setState(() => _busyTask = t.id);
    final result = await ref.read(careApiProvider).skipTask(t.id, reason);
    if (!mounted) return;
    setState(() => _busyTask = null);
    result.fold(
      onSuccess: (task) {
        _show(task);
        context.showDsSnackBar('Skipped — your RM will check it', type: DsSnackBarType.info);
        _refresh();
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  /// Photo buttons first (one per missing photo), then Done — enabled only
  /// when nothing is missing — and the secondary actions.
  Widget? _actions(CareTask t, {required bool today}) {
    if (!t.isOpen) return null;
    final busy = _busyTask == t.id;
    final missing = t.missingProof;
    final ready = t.proofComplete || _videoDone.contains(t.id);
    final nextTag = missing.isEmpty ? null : missing.first;
    final videoOk = t.proof?.videoInstead == true && !_videoDone.contains(t.id);
    final secondary = <Widget>[
      if (t.canAcknowledge) DsOutlineButton(label: 'Seen', onPressed: busy ? null : () => _seen(t)),
      if (t.isMeal) DsOutlineButton(label: 'Not eaten', onPressed: busy ? null : () => _notEaten(t)),
      DsOutlineButton(label: 'Skip', onPressed: busy ? null : () => _skip(t)),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (nextTag != null && !ready && today) ...[
          DsGradientButton(
            label: 'Take ${ProofTag.label(nextTag).toLowerCase()}${missing.length > 1 ? ' (${missing.length} to go)' : ''}',
            icon: Icons.photo_camera_rounded,
            isLoading: busy,
            onPressed: busy ? null : () => _photo(t, nextTag),
          ),
          if (videoOk) ...[
            const SizedBox(height: 8),
            DsOutlineButton(label: 'Record one video instead', onPressed: busy ? null : () => _photo(t, nextTag, video: true)),
          ],
          const SizedBox(height: 8),
        ],
        DsGradientButton(
          label: t.isVital ? 'Enter reading' : 'Mark done',
          icon: t.isVital ? Icons.dialpad_rounded : Icons.check_rounded,
          isLoading: busy && (ready || nextTag == null),
          onPressed: busy || !ready ? null : () => _done(t),
        ),
        if (!ready) ...[
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Add the photos first, then mark done.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.lightTextSecondary),
            ),
          ),
          // The server decides: accepted and flagged for the RM while photo
          // proof is optional, refused with its message once it is required.
          Center(
            child: TextButton(
              onPressed: busy ? null : () => _doneWithoutPhoto(t),
              child: const Text('Done without photo'),
            ),
          ),
        ],
        const SizedBox(height: 8),
        Row(
          children: [
            for (var i = 0; i < secondary.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: secondary[i]),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.placement;
    final dayAsync = _yesterday ? ref.watch(careDayProvider((pid: p.placementId, date: careYesterdayIst()))) : null;
    final tasks = [
      for (final t in _yesterday ? (dayAsync?.valueOrNull?.tasks ?? const <CareTask>[]) : p.tasks) _updated[t.id] ?? t,
    ];
    final gated = !_yesterday && p.needsFoodAck;
    final neverGive = p.foodChart?.redText;
    final summary = _yesterday ? (dayAsync?.valueOrNull?.summary ?? const CareSummary()) : p.summary;
    final report = _yesterday ? dayAsync?.valueOrNull?.report : p.report;
    final date = _yesterday ? careYesterdayIst() : careTodayIst();
    // Today's care is recorded only while checked in at this house (QA WP2.4).
    final shift = ref.watch(staffPlacementsTodayProvider);
    final offDuty = !_yesterday && shift.hasValue && shift.value!.checkedInAt != p.placementId;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.multiple) DsSection(p.clientName),
        if (p.hasPlan && !p.planAcknowledged)
          _PlanChangedBanner(
            changes: p.planChanges,
            onRead: () => _markPlanRead(context, ref, p.planId!),
            onOpen: () => context.push(StaffRoutes.carePlan(p.placementId)),
          ),
        if (gated)
          FoodSafetyPanel(
            chart: p.foodChart!,
            clientName: p.clientName,
            busy: _acking,
            onAcknowledge: () => _ackFoodChart(p.foodChart!),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            DsChoiceChip(label: 'Today', selected: !_yesterday, onTap: () => setState(() => _yesterday = false)),
            DsChoiceChip(label: 'Yesterday', selected: _yesterday, onTap: () => setState(() => _yesterday = true)),
            if (p.hasPlan)
              TextButton.icon(
                onPressed: () => context.push(StaffRoutes.carePlan(p.placementId)),
                icon: const Icon(Icons.assignment_rounded, size: 18),
                label: const Text('Care plan'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (dayAsync?.isLoading ?? false) const LinearProgressIndicator(),
        if (gated)
          const DsNote(
            tone: DsNoteTone.warning,
            text: 'Read today\'s food chart above and tap "I have read and understood" to open the checklist.',
          )
        else if (tasks.isEmpty)
          DsEmptyBlock(
            icon: Icons.event_available_rounded,
            title: 'Nothing on the list',
            message: p.hasPlan ? 'No medicines, checks or activities for this day.' : 'The family has not written a care plan yet.',
          )
        else ...[
          if (offDuty) ...[
            DsNote(
              tone: DsNoteTone.info,
              text: 'Check in at ${p.clientName} to record medicines, readings, meals and activities. '
                  'The list below is for reading until then.',
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => context.push(StaffRoutes.checkIn),
                icon: const Icon(Icons.login_rounded, size: 18),
                label: const Text('Check in'),
              ),
            ),
            const SizedBox(height: 4),
          ],
          CareSummaryRow(summary: summary),
          const SizedBox(height: 12),
          for (final t in tasks)
            CareTaskTile(
              task: t,
              neverGive: neverGive,
              showProofChecklist: true,
              actions: offDuty ? null : _actions(t, today: !_yesterday),
            ),
        ],
        const SizedBox(height: 8),
        DsListCard(
          icon: report == null ? Icons.edit_note_rounded : Icons.task_alt_rounded,
          iconColor: report == null ? null : AppColors.success,
          title: report == null ? 'Fill the daily report' : 'Daily report filled',
          subtitle: report == null ? 'Meals, water, sleep, mood, notes and photos' : 'Tap to update',
          onTap: () => context.push(
            StaffRoutes.careReport(p.placementId),
            extra: (date: date, report: report),
          ),
          trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _PlanChangedBanner extends StatelessWidget {
  const _PlanChangedBanner({required this.changes, required this.onRead, this.onOpen});
  final List<CareChange> changes;
  final Future<bool> Function() onRead;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBEB),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.warning, width: 1.4),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.campaign_rounded, color: AppColors.warning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'The care plan has changed — please read it first',
                    style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                  ),
                ),
              ],
            ),
            CareChangesList(changes: changes),
            const SizedBox(height: 12),
            Row(
              children: [
                if (onOpen != null) ...[
                  Expanded(child: DsOutlineButton(label: 'Open plan', onPressed: onOpen)),
                  const SizedBox(width: 10),
                ],
                Expanded(child: DsGradientButton(label: 'Mark as read', icon: Icons.done_all_rounded, onPressed: onRead)),
              ],
            ),
          ],
        ),
      );
}

/// Meal done: Full (default) or Partial, with an optional note.
class _MealDoneSheet extends StatefulWidget {
  const _MealDoneSheet({required this.task});
  final CareTask task;

  @override
  State<_MealDoneSheet> createState() => _MealDoneSheetState();
}

class _MealDoneSheetState extends State<_MealDoneSheet> {
  String _consumption = 'FULL';
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _SheetFrame(
        title: widget.task.title,
        children: [
          Text('How much was eaten?', style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.lightTextPrimary)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              DsChoiceChip(label: 'Full', selected: _consumption == 'FULL', onTap: () => setState(() => _consumption = 'FULL')),
              DsChoiceChip(label: 'Partial', selected: _consumption == 'PARTIAL', onTap: () => setState(() => _consumption = 'PARTIAL')),
            ],
          ),
          const SizedBox(height: 12),
          DsLabeledField(label: 'Note', controller: _notes, hint: 'e.g. Ate half', optional: true, textCapitalization: TextCapitalization.sentences),
          const SizedBox(height: 16),
          DsGradientButton(
            label: 'Mark done',
            icon: Icons.check_rounded,
            onPressed: () => Navigator.of(context).pop((
              consumption: _consumption,
              notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
            )),
          ),
        ],
      );
}

/// Meal not eaten: reason dropdown (Nausea · Refused · Fasting · Other);
/// Other needs a note.
class _NotEatenSheet extends StatefulWidget {
  const _NotEatenSheet();

  @override
  State<_NotEatenSheet> createState() => _NotEatenSheetState();
}

class _NotEatenSheetState extends State<_NotEatenSheet> {
  static const _reasons = {'NAUSEA': 'Nausea', 'REFUSED': 'Refused', 'FASTING': 'Fasting', 'OTHER': 'Other'};
  String? _reason;
  final _notes = TextEditingController();

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  bool get _ready => _reason != null && (_reason != 'OTHER' || _notes.text.trim().isNotEmpty);

  @override
  Widget build(BuildContext context) => _SheetFrame(
        title: 'Meal not eaten',
        children: [
          DropdownButtonFormField<String>(
            initialValue: _reason,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Why was it not eaten?'),
            items: [for (final e in _reasons.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
            onChanged: (v) => setState(() => _reason = v),
          ),
          const SizedBox(height: 12),
          DsLabeledField(
            label: 'What happened',
            controller: _notes,
            hint: 'The family sees this',
            optional: _reason != 'OTHER',
            maxLines: 3,
            minLines: 2,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 16),
          DsGradientButton(
            label: 'Save',
            icon: Icons.check_rounded,
            onPressed: !_ready
                ? null
                : () => Navigator.of(context).pop((
                      reason: _reason!,
                      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                    )),
          ),
        ],
      );
}

/// White bottom-sheet frame that scrolls when the keyboard or a short
/// screen leaves too little room.
class _SheetFrame extends StatelessWidget {
  const _SheetFrame({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: Container(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            top: false,
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
              children: [
                Text(title, style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary)),
                const SizedBox(height: 14),
                ...children,
              ],
            ),
          ),
        ),
      );
}

typedef _Reading = ({Map<String, dynamic> value, String? notes});

/// Number pad for a check. BP has two numbers. The reading turns red as
/// soon as it is outside the plan's range.
class _ReadingSheet extends StatefulWidget {
  const _ReadingSheet({required this.task});
  final CareTask task;

  @override
  State<_ReadingSheet> createState() => _ReadingSheetState();
}

class _ReadingSheetState extends State<_ReadingSheet> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  final _notes = TextEditingController();

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    _notes.dispose();
    super.dispose();
  }

  Widget _numberField(TextEditingController c, String label, bool outside, {bool bp = false}) => TextField(
        controller: c,
        autofocus: c == _a,
        // Blood pressure: whole numbers, at most 3 digits (QA WP2.4).
        keyboardType: bp ? TextInputType.number : const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(bp ? RegExp(r'[0-9]') : RegExp(r'[0-9.]')),
          LengthLimitingTextInputFormatter(bp ? 3 : 6),
        ],
        textAlign: TextAlign.center,
        onChanged: (_) => setState(() {}),
        style: GoogleFonts.plusJakartaSans(
          fontSize: 34,
          fontWeight: FontWeight.w800,
          color: outside ? AppColors.error : AppColors.lightTextPrimary,
        ),
        decoration: InputDecoration(labelText: label),
      );

  @override
  Widget build(BuildContext context) {
    final t = widget.task;
    final unit = '${t.target['unit'] ?? ''}';
    final a = num.tryParse(_a.text);
    final b = num.tryParse(_b.text);
    final type = '${t.target['type'] ?? ''}';
    // Impossible readings are typing mistakes: say so, and do not send them.
    final problem = t.isBp ? VitalLimits.bpProblem(a, b) : VitalLimits.problem(type, a, unit);
    final outside = problem == null && (t.isBp ? t.isOutside(sys: a, dia: b) : t.isOutside(v: a));
    final ready = (t.isBp ? a != null && b != null : a != null) && problem == null;
    final range = t.isBp
        ? 'Safe: ${t.target['systolic_min']}–${t.target['systolic_max']} / ${t.target['diastolic_min']}–${t.target['diastolic_max']} $unit'
        : (t.target['min'] != null || t.target['max'] != null)
            ? 'Safe: ${t.target['min'] ?? '…'}–${t.target['max'] ?? '…'} $unit'
            : unit;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.92),
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
           child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(t.title, style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary)),
              Text(range, style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.lightTextSecondary)),
              const SizedBox(height: 14),
              if (t.isBp)
                Row(
                  children: [
                    Expanded(child: _numberField(_a, 'Upper ($unit)', outside, bp: true)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('/', style: GoogleFonts.plusJakartaSans(fontSize: 34, fontWeight: FontWeight.w800)),
                    ),
                    Expanded(child: _numberField(_b, 'Lower ($unit)', outside, bp: true)),
                  ],
                )
              else
                _numberField(_a, unit.isEmpty ? 'Reading' : 'Reading ($unit)', outside),
              if (problem != null) ...[
                const SizedBox(height: 10),
                DsNote(tone: DsNoteTone.warning, text: '$problem Check the reading and enter it again.'),
              ],
              if (outside) ...[
                const SizedBox(height: 10),
                const DsNote(
                  tone: DsNoteTone.danger,
                  text: 'This is outside the safe range. The family and your RM will be alerted when you save.',
                ),
              ],
              const SizedBox(height: 12),
              DsLabeledField(label: 'Note', controller: _notes, hint: 'e.g. Felt dizzy', optional: true),
              const SizedBox(height: 16),
              DsGradientButton(
                label: 'Save reading',
                icon: Icons.check_rounded,
                onPressed: !ready
                    ? null
                    : () => Navigator.of(context).pop((
                          value: t.isBp ? {'systolic': a, 'diastolic': b} : {'value': a},
                          notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                        )),
              ),
            ],
           ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Care plan (read-only)
// ---------------------------------------------------------------------------

class StaffCarePlanScreen extends ConsumerWidget {
  const StaffCarePlanScreen({super.key, required this.placementId});
  final String placementId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(carePlanProvider(placementId));
    return DsPage(
      title: 'Care plan',
      onBack: () => _backOrHome(context),
      onRefresh: () async => ref.invalidate(carePlanProvider(placementId)),
      body: dsAsyncBody(
        async,
        onRetry: () => ref.invalidate(carePlanProvider(placementId)),
        builder: (view) {
          final plan = view.plan;
          if (plan == null) {
            return const [
              DsEmptyBlock(icon: Icons.assignment_rounded, title: 'No care plan yet', message: 'The family has not written one yet.'),
            ];
          }
          final pt = plan.patient;
          String vitalLabel(CareVital v) =>
              view.vitalTypes.where((t) => t.type == v.type).firstOrNull?.label ?? v.label ?? carePretty(v.type);
          return [
            if (view.staffAcknowledgedAt == null && plan.id != null)
              _PlanChangedBanner(
                changes: plan.changes,
                onRead: () => _markPlanRead(context, ref, plan.id!),
              )
            else
              DsNote(tone: DsNoteTone.success, text: 'You have read version ${plan.version} ✓'),
            const DsSection('Patient'),
            DsInfoCard(
              lines: [
                if (pt.name != null) DsInfoLine(Icons.person_rounded, 'Name', [pt.name!, if (pt.age != null) '${pt.age} yrs'].join(', ')),
                if (pt.mobility != null) DsInfoLine(Icons.accessible_rounded, 'Mobility', carePretty(pt.mobility!)),
                if (pt.conditions.isNotEmpty) DsInfoLine(Icons.healing_rounded, 'Conditions', pt.conditions.join(', ')),
                if (pt.allergies.isNotEmpty)
                  DsInfoLine(Icons.warning_amber_rounded, 'Allergies', pt.allergies.join(', '), valueColor: AppColors.error),
                if (pt.doctorName != null)
                  DsInfoLine(Icons.local_hospital_rounded, 'Doctor', [pt.doctorName!, if (pt.doctorPhone != null) pt.doctorPhone!].join(' · ')),
                if (pt.emergencyContactName != null)
                  DsInfoLine(
                    Icons.contact_emergency_rounded,
                    'Emergency',
                    [pt.emergencyContactName!, if (pt.emergencyContactPhone != null) pt.emergencyContactPhone!].join(' · '),
                  ),
              ],
            ),
            if (plan.medications.isNotEmpty) ...[
              const DsSection('Medicines'),
              for (final m in plan.medications)
                DsListCard(
                  icon: Icons.medication_rounded,
                  title: m.summary,
                  subtitle: [
                    m.times.join(', '),
                    carePretty(m.route),
                    if (m.foodRelation != 'ANY') '${carePretty(m.foodRelation)} food',
                    if (m.instructions != null) m.instructions!,
                  ].join(' · '),
                  trailing: m.prescriptionFileId == null ? null : _PrescriptionThumb(fileId: m.prescriptionFileId!),
                ),
            ],
            if (plan.vitals.isNotEmpty) ...[
              const DsSection('Checks'),
              for (final v in plan.vitals)
                DsListCard(icon: Icons.monitor_heart_rounded, title: vitalLabel(v), subtitle: v.times.join(', ')),
            ],
            if (plan.activities.isNotEmpty) ...[
              const DsSection('Activities'),
              for (final a in plan.activities)
                DsListCard(
                  icon: Icons.directions_walk_rounded,
                  title: a.title,
                  subtitle: [a.times.join(', '), if (a.durationMin != null) '${a.durationMin} min'].join(' · '),
                ),
            ],
            if (plan.dietNotes != null || plan.dos != null || plan.donts != null) ...[
              const DsSection('Notes from the family'),
              DsInfoCard(
                lines: [
                  if (plan.dietNotes != null) DsInfoLine(Icons.restaurant_rounded, 'Diet', plan.dietNotes!),
                  if (plan.dos != null) DsInfoLine(Icons.thumb_up_alt_rounded, 'Do', plan.dos!),
                  if (plan.donts != null) DsInfoLine(Icons.block_rounded, 'Don\'t', plan.donts!, valueColor: AppColors.error),
                ],
              ),
            ],
          ];
        },
      ),
    );
  }
}

class _PrescriptionThumb extends StatelessWidget {
  const _PrescriptionThumb({required this.fileId});
  final String fileId;

  @override
  Widget build(BuildContext context) => CareFileImage(fileId: fileId, size: 44);
}

// ---------------------------------------------------------------------------
// Daily report
// ---------------------------------------------------------------------------

typedef StaffCareReportArgs = ({String date, CareReport? report});

class StaffCareReportScreen extends ConsumerStatefulWidget {
  const StaffCareReportScreen({super.key, required this.placementId, this.args});
  final String placementId;
  final StaffCareReportArgs? args;

  @override
  ConsumerState<StaffCareReportScreen> createState() => _StaffCareReportScreenState();
}

class _StaffCareReportScreenState extends ConsumerState<StaffCareReportScreen> {
  static const _sleep = ['GOOD', 'FAIR', 'POOR'];
  static const _moods = ['HAPPY', 'CALM', 'SAD', 'IRRITABLE', 'CONFUSED'];
  static const _hygiene = ['BATH', 'ORAL_CARE', 'HAIR', 'NAILS', 'CLOTHES_CHANGED'];

  late final String _date = widget.args?.date ?? careTodayIst();
  late final CareReport? _initial = widget.args?.report;
  late final Map<String, TextEditingController> _meals = {
    for (final m in CareEnums.meals)
      m: TextEditingController(text: _initial?.meals.where((x) => x.meal == m).firstOrNull?.description),
  };
  late final _water = TextEditingController(text: _initial?.fluidIntakeMl?.toString());
  late final _notes = TextEditingController(text: _initial?.notes);
  late String? _sleepValue = _initial?.sleep;
  late String? _mood = _initial?.mood;
  late final Set<String> _hygieneDone = {
    for (final e in (_initial?.hygiene ?? const <String, dynamic>{}).entries) if (e.value == true) e.key.toUpperCase(),
  };
  late final List<String> _photos = [...?_initial?.photoFileIds];
  bool _saving = false;
  bool _uploading = false;

  @override
  void dispose() {
    for (final c in [..._meals.values, _water, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _addPhoto() async {
    setState(() => _uploading = true);
    final id = await carePickAndUpload(context, ref, placementId: widget.placementId);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      if (id != null) _photos.add(id);
    });
  }

  /// WP4.4: the main parts of the report must be filled before it is saved.
  String? _missing() {
    if (!_meals.values.any((c) => c.text.trim().isNotEmpty)) return 'Please write what the patient ate (at least one meal).';
    final water = int.tryParse(_water.text.trim());
    if (water == null) return 'Please enter how much water the patient drank (ml).';
    if (water < 0 || water > 10000) return 'Water must be between 0 and 10,000 ml.';
    if (_sleepValue == null) return 'Please choose how the patient slept.';
    if (_mood == null) return 'Please choose the patient\'s mood.';
    return null;
  }

  Future<void> _save() async {
    final missing = _missing();
    if (missing != null) {
      context.showDsSnackBar(missing, type: DsSnackBarType.warning);
      return;
    }
    setState(() => _saving = true);
    final body = {
      'placement_id': widget.placementId,
      'date': _date,
      'meals': [
        for (final e in _meals.entries)
          if (e.value.text.trim().isNotEmpty) CareReportMeal(meal: e.key, description: e.value.text.trim()).toJson(),
      ],
      if (int.tryParse(_water.text.trim()) != null) 'fluid_intake_ml': int.parse(_water.text.trim()),
      'sleep': ?_sleepValue,
      'mood': ?_mood,
      'hygiene': {for (final h in _hygiene) h.toLowerCase(): _hygieneDone.contains(h)},
      if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      'photo_file_ids': _photos,
    };
    final result = await ref.read(careApiProvider).saveDailyReport(body);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      onSuccess: (_) {
        ref.invalidate(staffCareTodayProvider);
        ref.invalidate(careDayProvider);
        context.showDsSnackBar('Daily report saved — the family can see it', type: DsSnackBarType.success);
        _backOrHome(context);
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  Widget _chips(String label, List<String> values, bool Function(String) isOn, void Function(String) onTap) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.lightTextPrimary)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [for (final v in values) DsChoiceChip(label: carePretty(v), selected: isOn(v), onTap: () => onTap(v))],
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) => DsPage(
        title: 'Daily report',
        subtitle: _date == careTodayIst() ? 'Today' : 'Yesterday',
        onBack: () => _backOrHome(context),
        bottom: DsGradientButton(
          label: 'Save report',
          icon: Icons.save_rounded,
          isLoading: _saving,
          onPressed: _saving || _uploading ? null : _save,
        ),
        body: [
          const DsSection('Meals', top: 4),
          for (final e in _meals.entries) ...[
            DsLabeledField(
              label: carePretty(e.key),
              controller: e.value,
              icon: Icons.restaurant_rounded,
              hint: 'What and how much',
              optional: true,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 10),
          ],
          DsLabeledField(
            label: 'Water (ml)',
            controller: _water,
            icon: Icons.water_drop_rounded,
            hint: 'e.g. 1500',
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const DsSection('How the day went'),
          _chips('Sleep', _sleep, (v) => _sleepValue == v, (v) => setState(() => _sleepValue = _sleepValue == v ? null : v)),
          _chips('Mood', _moods, (v) => _mood == v, (v) => setState(() => _mood = _mood == v ? null : v)),
          _chips('Hygiene done', _hygiene, _hygieneDone.contains,
              (v) => setState(() => _hygieneDone.contains(v) ? _hygieneDone.remove(v) : _hygieneDone.add(v))),
          DsLabeledField(
            label: 'Notes',
            controller: _notes,
            icon: Icons.edit_note_rounded,
            hint: 'Anything the family should know',
            optional: true,
            maxLines: 4,
            minLines: 3,
            textCapitalization: TextCapitalization.sentences,
          ),
          const DsSection('Photos', trailing: DsPill('Optional', color: AppColors.lightTextSecondary)),
          if (_photos.isNotEmpty) ...[
            CarePhotoStrip(fileIds: _photos, onRemove: (id) => setState(() => _photos.remove(id))),
            const SizedBox(height: 10),
          ],
          DsListCard(
            icon: Icons.add_a_photo_rounded,
            title: _uploading ? 'Uploading…' : 'Add a photo',
            subtitle: 'JPG, PNG or WebP, up to 5 MB',
            onTap: _uploading ? null : _addPhoto,
          ),
        ],
      );
}

// ---------------------------------------------------------------------------
// My score
// ---------------------------------------------------------------------------

/// Tasks done with photo proof ÷ (closed − excused) × 100, per household,
/// for the last 7 days.
class StaffCareScoreScreen extends ConsumerWidget {
  const StaffCareScoreScreen({super.key});

  static const _days = 7;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(staffScoreProvider(_days));
    return DsPage(
      title: 'My score',
      subtitle: 'Last $_days days',
      onBack: () => _backOrHome(context),
      onRefresh: () async => ref.invalidate(staffScoreProvider(_days)),
      body: dsAsyncBody(
        async,
        onRetry: () => ref.invalidate(staffScoreProvider(_days)),
        builder: (score) {
          if (score.placements.isEmpty) {
            return const [
              DsEmptyBlock(
                icon: Icons.emoji_events_rounded,
                title: 'No score yet',
                message: 'Your score appears once you have care tasks at a home.',
              ),
            ];
          }
          return [
            for (final p in score.placements) ...[
              if (score.placements.length > 1) DsSection(p.clientName),
              CareScoreHero(
                score: p.average,
                caption: 'Tasks done with photo proof',
                subtitle: score.placements.length > 1 ? null : p.clientName,
              ),
              const SizedBox(height: 12),
              CareScoreBars(days: p.days),
              const SizedBox(height: 12),
              _TodayCounts(day: p.days.where((d) => d.date == careTodayIst()).firstOrNull),
              const SizedBox(height: 18),
            ],
            const DsNote(
              text: 'Score = tasks done with photo proof ÷ (closed tasks − tasks the RM excused) × 100. '
                  'Missed and skipped tasks count as not done. Today keeps changing until the day ends.',
            ),
          ];
        },
      ),
    );
  }
}

class _TodayCounts extends StatelessWidget {
  const _TodayCounts({required this.day});
  final CareScoreDay? day;

  @override
  Widget build(BuildContext context) {
    final d = day;
    if (d == null) return const SizedBox.shrink();
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        DsPill('Today: ${d.doneWithProof} with proof', color: AppColors.success, icon: Icons.photo_camera_rounded),
        DsPill('${d.closed} of ${d.scheduled} closed', icon: Icons.checklist_rounded),
        if (d.missed > 0) DsPill('${d.missed} missed', color: AppColors.error, icon: Icons.error_rounded),
        if (d.skipped > 0) DsPill('${d.skipped} skipped', color: AppColors.lightTextSecondary),
        if (d.flagged > 0) DsPill('${d.flagged} flagged', color: AppColors.warning, icon: Icons.flag_rounded),
        if (d.excepted > 0) DsPill('${d.excepted} excused', color: AppColors.lightTextSecondary),
      ],
    );
  }
}
