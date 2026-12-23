import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/extensions/context_extensions.dart';
import '../../../../../design_system/design_system.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../domain/models/client_models.dart';
import '../../navigation/client_routes.dart';
import '../../providers/client_providers.dart';
import '../../../../../core/series/series_catalog.dart';
import '../care/client_care_screens.dart';
import 'staff_details_card.dart';

void _staffBack(BuildContext context) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(ClientRoutes.staff);
  }
}

bool _isLate(String status) => status.toUpperCase() == 'LATE';
bool _isAbsent(String status) => status.toUpperCase() == 'ABSENT';

/// Gradient staff header used across the staff screens.
class _StaffHero extends StatelessWidget {
  const _StaffHero({
    required this.name,
    required this.subtitle,
    this.badge,
    this.badgeIcon = Icons.verified_rounded,
    this.stats = const [],
  });

  final String name;
  final String subtitle;
  final String? badge;
  final IconData badgeIcon;
  final List<Widget> stats;

  @override
  Widget build(BuildContext context) {
    return DsGradientCard(
      child: Column(
        children: [
          Row(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(
                        colors: [AppColors.sunYellow, AppColors.secondary, AppColors.sunYellow],
                      ),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: DsInitialsAvatar(name: name, size: 64, radius: 32),
                    ),
                  ).animate().scaleXY(begin: 0.6, end: 1, duration: 600.ms, curve: Curves.elasticOut),
                  Positioned(
                    right: -2,
                    bottom: -2,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                      child: Icon(badgeIcon, size: 16, color: AppColors.iconAccent),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.4,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Colors.white.withValues(alpha: 0.8),
                      ),
                    ),
                    if (badge != null) ...[
                      const SizedBox(height: 8),
                      DsGlassPill(badge!.toUpperCase(), icon: badgeIcon),
                    ],
                  ],
                ),
              ),
            ],
          ),
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                for (var i = 0; i < stats.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(child: stats[i]),
                ],
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Animated ring with a centered value.
class _Ring extends StatelessWidget {
  const _Ring({required this.value, required this.label, required this.caption, this.size = 120, this.color});
  final double value;
  final String label;
  final String caption;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.primary;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: 1100.ms,
        curve: Curves.easeOutCubic,
        builder: (_, v, _) => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.expand(
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: size * 0.08,
                strokeCap: StrokeCap.round,
                backgroundColor: c.withValues(alpha: 0.12),
                color: c,
              ),
            ),
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  child: Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: size * 0.24,
                      height: 1,
                      fontWeight: FontWeight.w800,
                      color: AppColors.lightTextPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  caption,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.lightTextSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Staff tab.
class ClientStaffTabScreen extends ConsumerWidget {
  const ClientStaffTabScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignedStaff = ref.watch(clientAssignedStaffProvider);
    final history = ref.watch(clientAttendanceHistoryProvider).valueOrNull ?? const <ClientAttendanceRecord>[];
    final l10n = context.l10n;

    return DsPage(
      title: 'Your staff',
      subtitle: l10n.professionalProfile,
      showBack: false,
      onRefresh: () async {
        ref.invalidate(clientAssignedStaffProvider);
        ref.invalidate(clientAttendanceHistoryProvider);
      },
      actions: [
        DsPageAction(
          icon: Icons.notifications_rounded,
          tooltip: l10n.notifications,
          onPressed: () => context.push(ClientRoutes.notifications),
        ),
      ],
      body: dsAsyncBody(
        assignedStaff,
        onRetry: () => ref.invalidate(clientAssignedStaffProvider),
        builder: (list) {
          if (list.isEmpty) {
            return const [
              DsEmptyBlock(
                icon: Icons.people_alt_rounded,
                title: 'No staff assigned yet',
                message: 'Your assigned staff will appear here once deployed.',
              ),
            ];
          }
          final staff = list.first;
          final profile = ref.watch(clientStaffProfileProvider(staff.staffId)).valueOrNull;
          final deployed = staff.status == 'ACTIVE_DEPLOYED';
          // Only what the server knows about this person (QA WP1.1): no invented
          // biography, past employers, skills or activity.
          final skills = profile?.skills ?? const <String>[];
          final recent = history.take(14).toList();

          return [
            _StaffHero(
              name: staff.fullName ?? 'Staff',
              subtitle: [if (staff.series != null) SeriesDisplay.label(staff.series), if (staff.staffCode != null) staff.staffCode!].join(' · '),
              badge: deployed ? 'Actively deployed' : 'On trial',
              badgeIcon: deployed ? Icons.verified_rounded : Icons.hourglass_top_rounded,
              stats: [
                DsGlassStat(
                  value: profile?.attendancePercent != null ? '${profile!.attendancePercent!.round()}%' : '—',
                  label: 'Attendance',
                  icon: Icons.event_available_rounded,
                ),
                DsGlassStat(
                  value: profile?.performanceScore != null ? profile!.performanceScore!.toStringAsFixed(1) : '—',
                  label: 'Rating',
                  icon: Icons.star_rounded,
                ),
                DsGlassStat(
                  value: profile?.isVerified == true ? 'Yes' : '—',
                  label: 'Verified',
                  icon: Icons.verified_user_rounded,
                ),
              ],
            ),
            const SizedBox(height: 14),
            ClientDailyCareLinks(staff: list),
            Row(
              children: [
                Expanded(
                  child: DsGradientButton(
                    label: 'View profile',
                    icon: Icons.badge_rounded,
                    onPressed: () => context.push(ClientRoutes.staffProfile(staff.staffId)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DsOutlineButton(
                    label: 'Attendance',
                    icon: Icons.calendar_month_rounded,
                    onPressed: () => context.push(ClientRoutes.staffAttendance(staff.staffId)),
                  ),
                ),
              ],
            ),
            if (skills.isNotEmpty) ...[
              DsSection(l10n.expertiseSkills),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (var i = 0; i < skills.length; i++)
                    _SkillChip(label: skills[i])
                        .animate(delay: (50 * i).ms)
                        .fadeIn(duration: 250.ms)
                        .scaleXY(begin: 0.85, end: 1, curve: Curves.easeOutBack),
                ],
              ),
            ],
            DsSection(l10n.attendanceRecordLabel),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: dsCardDecoration(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const DsIconTile(Icons.calendar_month_rounded, size: 40),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          l10n.monthlyPunctuality,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.lightTextPrimary,
                          ),
                        ),
                      ),
                      DsPill(
                        profile?.attendancePercent != null ? '${profile!.attendancePercent!.round()}%' : '—',
                        color: AppColors.success,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (recent.isEmpty)
                    Text(
                      'No attendance logged yet.',
                      style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.lightTextSecondary),
                    )
                  else
                    _DayDots(records: recent),
                ],
              ),
            ),
          ];
        },
      ),
    );
  }
}

class _DayDots extends StatelessWidget {
  const _DayDots({required this.records});
  final List<ClientAttendanceRecord> records;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (var i = 0; i < records.length; i++)
          Tooltip(
            message: '${records[i].date} · ${records[i].status}',
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: _isAbsent(records[i].status)
                    ? AppColors.error.withValues(alpha: 0.15)
                    : _isLate(records[i].status)
                        ? AppColors.warning
                        : AppColors.primary,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(
                _isAbsent(records[i].status) ? Icons.close_rounded : Icons.check_rounded,
                size: 15,
                color: _isAbsent(records[i].status) ? AppColors.error : Colors.white,
              ),
            ).animate(delay: (30 * i).ms).scaleXY(begin: 0.4, end: 1, curve: Curves.easeOutBack),
          ),
      ],
    );
  }
}

class _SkillChip extends StatelessWidget {
  const _SkillChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: AppColors.lightBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.check_circle_rounded, size: 15, color: AppColors.iconAccent),
          const SizedBox(width: 6),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: AppColors.lightTextPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Staff profile detail.
class ClientStaffProfileScreen extends ConsumerWidget {
  const ClientStaffProfileScreen({super.key, required this.staffId});
  final String staffId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(clientStaffProfileProvider(staffId));
    final l10n = context.l10n;

    return DsPage(
      title: l10n.staffProfile,
      onBack: () => _staffBack(context),
      onRefresh: () async => ref.invalidate(clientStaffProfileProvider(staffId)),
      body: dsAsyncBody(
        profile,
        onRetry: () => ref.invalidate(clientStaffProfileProvider(staffId)),
        builder: (s) => [
          _StaffHero(
            name: s.fullName,
            subtitle: '${SeriesDisplay.label(s.series)} · ${s.staffCode}',
            badge: s.isVerified ? 'Verified' : 'Verification pending',
            badgeIcon: s.isVerified ? Icons.verified_rounded : Icons.hourglass_top_rounded,
            stats: [
              DsGlassStat(
                value: s.isVerified ? 'Verified' : 'Pending',
                label: 'Verification',
                icon: Icons.verified_user_rounded,
              ),
              DsGlassStat(
                value: switch (s.pvStatus.toUpperCase()) {
                  'CLEAR' => 'Clear',
                  'IN_PROGRESS' || 'SUBMITTED' => 'In progress',
                  'ADVERSE' => 'Not clear',
                  'EXPIRED' => 'Expired',
                  _ => 'Not started',
                },
                label: 'Police check',
                icon: Icons.security_rounded,
              ),
            ],
          ),
          const SizedBox(height: 14),
          StaffDetailsCard(profile: s),
          if (s.videoCertAvailable) ...[
            const SizedBox(height: 14),
            const DsNote(
              tone: DsNoteTone.success,
              title: 'Video certified',
              text: 'This staff member has completed HomeGenny\'s video training.',
            ),
          ],
          const DsSection('Explore'),
          DsAdaptiveGrid(
            children: [
              DsListCard(
                margin: EdgeInsets.zero,
                icon: Icons.calendar_month_rounded,
                title: l10n.attendance,
                subtitle: l10n.attendanceRecordSub,
                onTap: () => context.push(ClientRoutes.staffAttendance(staffId)),
              ),
              DsListCard(
                margin: EdgeInsets.zero,
                icon: Icons.insights_rounded,
                title: l10n.performance,
                subtitle: 'Rating and reviews',
                onTap: () => context.push(ClientRoutes.staffPerformance(staffId)),
              ),
            ],
          ),
          const DsSection('Need a change?'),
          DsListCard(
            icon: Icons.swap_horiz_rounded,
            iconColor: AppColors.error,
            title: l10n.replacement,
            subtitle: l10n.manage,
            onTap: () => context.push(ClientRoutes.replacementRequest),
          ),
        ],
      ),
    );
  }
}

/// Staff attendance view.
class ClientStaffAttendanceScreen extends ConsumerWidget {
  const ClientStaffAttendanceScreen({super.key, required this.staffId});
  final String staffId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(clientAttendanceHistoryProvider);
    final profile = ref.watch(clientStaffProfileProvider(staffId)).valueOrNull;

    return DsPage(
      title: context.l10n.attendance,
      subtitle: profile?.fullName,
      onBack: () => _staffBack(context),
      onRefresh: () async {
        ref.invalidate(clientAttendanceHistoryProvider);
        ref.invalidate(clientStaffProfileProvider(staffId));
      },
      bottom: DsGradientButton(
        label: 'Raise an issue',
        icon: Icons.flag_rounded,
        onPressed: () => context.push(ClientRoutes.attendanceRaiseIssue),
      ),
      body: dsAsyncBody(
        history,
        onRetry: () => ref.invalidate(clientAttendanceHistoryProvider),
        builder: (list) {
          final late = list.where((r) => _isLate(r.status)).length;
          final absent = list.where((r) => _isAbsent(r.status)).length;
          final onTime = list.length - late - absent;
          final percent = profile?.attendancePercent ??
              (list.isEmpty ? null : (onTime + late) / list.length * 100);

          return [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: dsCardDecoration(),
              child: Row(
                children: [
                  _Ring(
                    value: (percent ?? 0) / 100,
                    label: percent != null ? '${percent.round()}%' : '—',
                    caption: 'PRESENT',
                    color: AppColors.success,
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      children: [
                        _StatLine(color: AppColors.success, label: 'On time', value: '$onTime days'),
                        const SizedBox(height: 10),
                        _StatLine(color: AppColors.warning, label: 'Delayed', value: '$late days'),
                        const SizedBox(height: 10),
                        _StatLine(color: AppColors.error, label: 'Absent', value: '$absent days'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            DsSection('Recent logs', trailing: DsPill('${list.length}')),
            if (list.isEmpty)
              const DsEmptyBlock(
                icon: Icons.event_busy_rounded,
                title: 'No logs yet',
                message: 'Attendance logs will appear here after the first shift.',
              )
            else
              for (var i = 0; i < list.length; i++)
                _LogCard(record: list[i])
                    .animate(delay: (40 * i.clamp(0, 10)).ms)
                    .fadeIn(duration: 280.ms)
                    .slideX(begin: 0.05, end: 0),
            const SizedBox(height: 6),
            const DsNote(
              title: 'Notice a discrepancy?',
              text: 'If attendance records don\'t match what you saw, raise an issue and we\'ll audit it.',
            ),
          ];
        },
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({required this.color, required this.label, required this.value});
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.lightTextSecondary),
          ),
        ),
        Text(
          value,
          style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
        ),
      ],
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.record});
  final ClientAttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final r = record;
    final (color, label, icon) = _isAbsent(r.status)
        ? (AppColors.error, 'Absent', Icons.cancel_rounded)
        : _isLate(r.status)
            ? (AppColors.warning, 'Delayed', Icons.schedule_rounded)
            : (AppColors.success, 'Present', Icons.check_circle_rounded);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: dsCardDecoration(radius: 20),
      child: Row(
        children: [
          DsIconTile(icon, color: color, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  DateFormatter.day(r.date),
                  style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                ),
                Text(
                  // WP4.3: readable times, not the raw ISO text.
                  'In ${DateFormatter.time(r.checkIn, fallback: '—')}  ·  Out ${DateFormatter.time(r.checkOut, fallback: '—')}'
                      '${r.worked != null ? '  ·  ${r.worked}' : ''}',
                  style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary),
                ),
              ],
            ),
          ),
          DsPill(label, color: color),
        ],
      ),
    );
  }
}

/// Staff performance.
class ClientStaffPerformanceScreen extends ConsumerWidget {
  const ClientStaffPerformanceScreen({super.key, required this.staffId});
  final String staffId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profile = ref.watch(clientStaffProfileProvider(staffId));

    return DsPage(
      title: context.l10n.performance,
      subtitle: 'Service excellence report',
      onBack: () => _staffBack(context),
      onRefresh: () async => ref.invalidate(clientStaffProfileProvider(staffId)),
      body: dsAsyncBody(
        profile,
        onRetry: () => ref.invalidate(clientStaffProfileProvider(staffId)),
        builder: (s) {
          final score = s.performanceScore;
          return [
            Container(
              padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
              decoration: dsCardDecoration(),
              child: Column(
                children: [
                  _Ring(
                    value: score != null ? score / 5 : 0,
                    label: score != null ? score.toStringAsFixed(1) : '—',
                    caption: 'SCORE / 5',
                    size: 150,
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 5; i++)
                        Icon(
                          score != null && i < score.round() ? Icons.star_rounded : Icons.star_outline_rounded,
                          color: AppColors.sunYellow,
                          size: 26,
                        ).animate(delay: (100 * i).ms).scaleXY(begin: 0, end: 1, curve: Curves.elasticOut, duration: 600.ms),
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (score != null && score >= 4.5)
                    const DsPill('Elite partner', color: AppColors.secondary, icon: Icons.workspace_premium_rounded),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _MetricTile(
                    icon: Icons.schedule_rounded,
                    value: s.attendancePercent != null ? '${s.attendancePercent!.round()}%' : '—',
                    label: 'Punctuality',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _MetricTile(
                    icon: Icons.reviews_rounded,
                    value: '${s.reviews.length}',
                    label: 'Reviews',
                  ),
                ),
              ],
            ),
            DsSection('Recent reviews', trailing: DsPill('${s.reviews.length}')),
            if (s.reviews.isEmpty)
              const DsEmptyBlock(
                icon: Icons.rate_review_rounded,
                title: 'No reviews yet',
                message: 'Reviews from your household will show up here.',
              )
            else
              for (final r in s.reviews) _ReviewCard(review: r),
          ];
        },
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({required this.icon, required this.value, required this.label});
  final IconData icon;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: dsCardDecoration(radius: 20),
      child: Column(
        children: [
          DsIconTile(icon, size: 38),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: GoogleFonts.plusJakartaSans(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.lightTextSecondary),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.review});
  final ClientReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: dsCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              DsInitialsAvatar(name: r.reviewerName, size: 38),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.reviewerName,
                      style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.lightTextPrimary),
                    ),
                    Text(r.date, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.lightTextSecondary)),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 5; i++)
                    Icon(
                      i < r.rating.round() ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: AppColors.sunYellow,
                      size: 16,
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '“${r.comment}”',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              height: 1.55,
              fontStyle: FontStyle.italic,
              color: const Color(0xFF374151),
            ),
          ),
        ],
      ),
    );
  }
}
