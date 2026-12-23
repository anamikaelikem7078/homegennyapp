import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/constants/api_constants.dart';
import '../../../../../core/constants/storage_keys.dart';
import '../../../../../core/di/injection.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/attendance_card_models.dart';
import '../../navigation/client_routes.dart';
import '../../providers/attendance_approval_providers.dart';
import '../../providers/client_providers.dart';
import 'client_confirm_days_screen.dart' show askAttendanceDispute;

const _ink = Color(0xFF0F172A);
const _muted = Color(0xFF64748B);

final _accessTokenProvider = FutureProvider.autoDispose<String?>(
  (ref) => ref.watch(secureStorageProvider).read(StorageKeys.accessToken),
);

/// Dot colour for a day's `color`.
Color cardDayColor(String color) => switch (color) {
      CardDayColor.green => const Color(0xFF16A34A),
      CardDayColor.amber => const Color(0xFFF59E0B),
      CardDayColor.red => const Color(0xFFDC2626),
      CardDayColor.blue => const Color(0xFF2563EB),
      CardDayColor.purple => const Color(0xFF7C3AED),
      _ => const Color(0xFFCBD5E1),
    };

/// "Attendance approval": Week | Month tabs, ‹ › between periods, one card
/// per staff member with a single Approve button. Opens on the last
/// finished week / month unless [initialAnchor] says otherwise.
class ClientAttendanceApprovalScreen extends ConsumerStatefulWidget {
  const ClientAttendanceApprovalScreen({super.key, this.initialType = CardPeriodType.week, this.initialAnchor});

  final CardPeriodType initialType;

  /// Any day of the week (YYYY-MM-DD) or the month (YYYY-MM).
  final String? initialAnchor;

  @override
  ConsumerState<ClientAttendanceApprovalScreen> createState() => _ClientAttendanceApprovalScreenState();
}

class _ClientAttendanceApprovalScreenState extends ConsumerState<ClientAttendanceApprovalScreen> {
  late CardPeriodType _type = widget.initialType;

  /// Where each tab is; null = the last finished period.
  late final Map<CardPeriodType, String?> _anchor = {widget.initialType: widget.initialAnchor};

  /// Placement ids with an approve in flight.
  final Set<String> _busy = {};

  CardsQuery get _query => (type: _type, anchor: _anchor[_type]);

  void _refresh() {
    ref
      ..invalidate(attendanceCardsProvider)
      ..invalidate(pendingAttendanceCardsProvider)
      ..invalidate(clientPendingApprovalsProvider)
      ..invalidate(clientAttendanceHistoryProvider);
  }

  Future<void> _approve(AttendanceCardsPage page, AttendanceCard card) async {
    final period = page.period;
    if (period.type == CardPeriodType.month) {
      final ok = await DsConfirmationDialog.show(
        context: context,
        title: 'Approve ${period.label}?',
        message: 'You confirm ${card.staff.firstName}\'s attendance for the month. '
            'Your invoice for this month is made after you approve.',
        confirmLabel: 'Approve',
        icon: Icons.fact_check_rounded,
      );
      if (ok != true || !mounted) return;
    }
    setState(() => _busy.add(card.placementId));
    final result = await ref.read(attendanceApprovalApiProvider).approveCard(
          placementId: card.placementId,
          type: period.type,
          anchor: period.anchor,
        );
    if (!mounted) return;
    setState(() => _busy.remove(card.placementId));
    result.fold(
      onSuccess: (_) {
        context.showDsSnackBar('${card.staff.firstName}\'s attendance approved', type: DsSnackBarType.success);
        _refresh();
      },
      onError: (f) {
        context.showDsSnackBar(f.message, type: DsSnackBarType.error);
        // Not over yet / a day under review: the card is out of date.
        if (f.errorCode == 'PERIOD_NOT_ENDED' || f.errorCode == 'DAY_DISPUTED') _refresh();
      },
    );
  }

  Future<void> _dispute(AttendanceCard card, CardDay day) async {
    final id = day.attendanceId;
    if (id == null || day.future || day.isDisputed) return;
    final input = await askAttendanceDispute(context, date: day.date, staffName: card.staff.firstName);
    if (input == null || !mounted) return;
    final result = await ref.read(attendanceApprovalApiProvider).dispute(id, reason: input.reason, actual: input.actual);
    if (!mounted) return;
    result.fold(
      onSuccess: (_) {
        context.showDsSnackBar('Sent to your RM for review', type: DsSnackBarType.success);
        _refresh();
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  void _goTo(String? anchor) {
    if (anchor == null) return;
    setState(() => _anchor[_type] = anchor);
  }

  @override
  Widget build(BuildContext context) {
    final page = ref.watch(attendanceCardsProvider(_query));
    final data = page.valueOrNull;

    return DsPage(
      title: 'Attendance approval',
      subtitle: data?.period.label,
      onBack: () => context.canPop() ? context.pop() : context.go(ClientRoutes.dashboard),
      onRefresh: () async => _refresh(),
      body: [
        _PeriodTabs(
          value: _type,
          onChanged: (t) => setState(() => _type = t),
        ),
        const SizedBox(height: 12),
        _PeriodNavigator(
          label: data?.period.label ?? (_type == CardPeriodType.week ? 'Week' : 'Month'),
          onPrevious: data?.previous == null ? null : () => _goTo(data!.previous),
          onNext: data?.next == null ? null : () => _goTo(data!.next),
        ),
        const SizedBox(height: 14),
        ...dsAsyncBody(
          page,
          onRetry: () => ref.invalidate(attendanceCardsProvider(_query)),
          builder: (p) {
            if (p.cards.isEmpty) {
              return [
                DsEmptyBlock(
                  icon: Icons.event_busy_rounded,
                  color: AppColors.lightTextSecondary,
                  title: 'No attendance',
                  message: p.period.type == CardPeriodType.week
                      ? 'No staff marked attendance this week.'
                      : 'No staff marked attendance this month.',
                ),
              ];
            }
            return [
              if (p.period.type == CardPeriodType.month) ...[
                const DsNote(text: 'Approving a month sends it for invoicing. No invoice is made until you approve.'),
                const SizedBox(height: 14),
              ],
              for (var i = 0; i < p.cards.length; i++)
                AttendanceApprovalCard(
                  card: p.cards[i],
                  periodLabel: p.period.label,
                  type: p.period.type,
                  busy: _busy.contains(p.cards[i].placementId),
                  onApprove: _busy.isEmpty ? () => _approve(p, p.cards[i]) : null,
                  onDayTap: (d) => _dispute(p.cards[i], d),
                ).animate(delay: (50 * i.clamp(0, 8)).ms).fadeIn(duration: 280.ms).slideY(begin: 0.05, end: 0),
              const SizedBox(height: 4),
              const _Legend(),
              const SizedBox(height: 8),
              Text(
                'Tap a day that looks wrong to send it to your RM.',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(fontSize: 12, color: _muted),
              ),
            ];
          },
        ),
      ],
    );
  }
}

class _PeriodTabs extends StatelessWidget {
  const _PeriodTabs({required this.value, required this.onChanged});
  final CardPeriodType value;
  final ValueChanged<CardPeriodType> onChanged;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.lightBorder),
        ),
        child: Row(
          children: [
            for (final (t, label) in const [(CardPeriodType.week, 'Week'), (CardPeriodType.month, 'Month')])
              Expanded(
                child: GestureDetector(
                  onTap: () => onChanged(t),
                  child: AnimatedContainer(
                    duration: 200.ms,
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    decoration: BoxDecoration(
                      color: value == t ? AppColors.primary : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      label,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: value == t ? Colors.white : _ink,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
}

class _PeriodNavigator extends StatelessWidget {
  const _PeriodNavigator({required this.label, this.onPrevious, this.onNext});
  final String label;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          IconButton(
            onPressed: onPrevious,
            tooltip: 'Previous',
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 15.5, fontWeight: FontWeight.w800, color: _ink),
            ),
          ),
          IconButton(
            onPressed: onNext,
            tooltip: 'Next',
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ],
      );
}

/// One staff member's week or month: photo, name · kind, days present, a
/// dot per day, and the Approve button (or why it can't be approved yet).
class AttendanceApprovalCard extends ConsumerWidget {
  const AttendanceApprovalCard({
    super.key,
    required this.card,
    required this.periodLabel,
    required this.type,
    this.busy = false,
    this.onApprove,
    this.onDayTap,
  });

  final AttendanceCard card;
  final String periodLabel;
  final CardPeriodType type;
  final bool busy;
  final VoidCallback? onApprove;
  final ValueChanged<CardDay>? onDayTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final staff = card.staff;
    final approval = card.approval;
    final token = ref.watch(_accessTokenProvider).valueOrNull;
    final presentText = card.summary.halfDay > 0
        ? '${card.summary.present} present · ${card.summary.halfDay} half'
        : '${card.summary.present} present';

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: dsCardDecoration(radius: 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _StaffPhoto(photoUrl: staff.photoUrl, name: staff.firstName, token: token),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [staff.firstName, if (staff.seriesLabel != null) staff.seriesLabel].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: _ink),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            periodLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: _muted, fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          presentText,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.success,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _DayDots(days: card.days, type: type, onTap: onDayTap),
          if (approval.changedAfterApproval) ...[
            const SizedBox(height: 12),
            const DsNote(
              tone: DsNoteTone.warning,
              text: 'Attendance changed after you approved it. Please check and approve again.',
            ),
          ],
          const SizedBox(height: 14),
          _ApprovalAction(approval: approval, busy: busy, onApprove: card.canApprove ? onApprove : null),
        ],
      ),
    );
  }
}

class _ApprovalAction extends StatelessWidget {
  const _ApprovalAction({required this.approval, required this.busy, this.onApprove});
  final CardApproval approval;
  final bool busy;
  final VoidCallback? onApprove;

  @override
  Widget build(BuildContext context) {
    if (approval.isApproved && !approval.changedAfterApproval) {
      final who = approval.byRm ? 'Approved by your RM' : 'Approved ✓';
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.success.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.success.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.verified_rounded, color: AppColors.success, size: 20),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                approval.approvedAt == null ? who : '$who · ${DateFormatter.timestamp(approval.approvedAt)}',
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.success),
              ),
            ),
          ],
        ),
      );
    }

    final reason = approval.blockedReason;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DsGradientButton(
          label: 'Approve attendance',
          icon: Icons.check_rounded,
          isLoading: busy,
          onPressed: busy ? null : onApprove,
        ),
        if (onApprove == null && reason != null) ...[
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                approval.status == CardApprovalStatus.blocked ? Icons.report_rounded : Icons.schedule_rounded,
                size: 15,
                color: approval.status == CardApprovalStatus.blocked ? const Color(0xFF7C3AED) : _muted,
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  reason,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: _muted, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Week: 7 columns M–S, letter over dot over date. Month: rows of 7, dot
/// over the day number.
class _DayDots extends StatelessWidget {
  const _DayDots({required this.days, required this.type, this.onTap});
  final List<CardDay> days;
  final CardPeriodType type;
  final ValueChanged<CardDay>? onTap;

  @override
  Widget build(BuildContext context) {
    final rows = <List<CardDay?>>[];
    for (var i = 0; i < days.length; i += 7) {
      final row = <CardDay?>[...days.sublist(i, (i + 7).clamp(0, days.length))];
      while (row.length < 7) {
        row.add(null);
      }
      rows.add(row);
    }
    final week = type == CardPeriodType.week;
    return Column(
      children: [
        for (final row in rows)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                for (final d in row)
                  Expanded(
                    child: d == null ? const SizedBox.shrink() : _DayCell(day: d, showLetter: week, onTap: onTap),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({required this.day, required this.showLetter, this.onTap});
  final CardDay day;
  final bool showLetter;
  final ValueChanged<CardDay>? onTap;

  @override
  Widget build(BuildContext context) {
    final color = cardDayColor(day.color);
    final hollow = day.color == CardDayColor.grey || day.future;
    final tappable = onTap != null && day.isMarked && !day.future && !day.isDisputed;
    final small = GoogleFonts.plusJakartaSans(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w700);
    return Tooltip(
      message: '${day.dayName.isEmpty ? DateFormatter.day(day.date) : '${day.dayName}, ${DateFormatter.day(day.date)}'}'
          ' · ${day.isDisputed ? 'Under RM review' : day.attendanceLabel}',
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: tappable ? () => onTap!(day) : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (showLetter) ...[
                Text(day.dayShort.isNotEmpty ? day.dayShort : (day.dayAbbr.isNotEmpty ? day.dayAbbr[0] : ''), style: small),
                const SizedBox(height: 6),
              ],
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: hollow ? Colors.transparent : color,
                  border: Border.all(color: hollow ? const Color(0xFFCBD5E1) : color, width: 2),
                ),
              ),
              const SizedBox(height: 5),
              Text('${day.dayOfMonth}', style: small.copyWith(color: _ink)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    const items = [
      (CardDayColor.green, 'Present'),
      (CardDayColor.amber, 'Half day'),
      (CardDayColor.red, 'Absent'),
      (CardDayColor.blue, 'Leave'),
      (CardDayColor.grey, 'Not marked / off'),
      (CardDayColor.purple, 'Under RM review'),
    ];
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 14,
      runSpacing: 6,
      children: [
        for (final (c, label) in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c == CardDayColor.grey ? Colors.transparent : cardDayColor(c),
                  border: Border.all(color: cardDayColor(c), width: 1.5),
                ),
              ),
              const SizedBox(width: 5),
              Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600)),
            ],
          ),
      ],
    );
  }
}

/// `photo_url` needs the bearer token and 404s when no photo is on file —
/// initials then.
class _StaffPhoto extends StatelessWidget {
  const _StaffPhoto({required this.photoUrl, required this.name, required this.token});
  final String? photoUrl;
  final String name;
  final String? token;

  @override
  Widget build(BuildContext context) {
    final fallback = DsInitialsAvatar(name: name, size: 46, radius: 23);
    final url = photoUrl;
    if (url == null || url.isEmpty || token == null) return fallback;
    return ClipOval(
      child: Image.network(
        url.startsWith('http') ? url : '${ApiConstants.baseUrl}$url',
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        headers: {ApiConstants.headerAuthorization: '${ApiConstants.bearerPrefix}$token'},
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
