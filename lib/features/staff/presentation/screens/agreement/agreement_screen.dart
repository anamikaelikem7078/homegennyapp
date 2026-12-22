import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/utils/date_formatter.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/staff_models.dart';
import '../../navigation/staff_routes.dart';
import '../../providers/staff_providers.dart';

/// The staff member's agreements, as the server holds them (QA R9 / WP1.7).
///
/// Signing is done with the Relationship Manager: the RM starts it, a code
/// comes to the staff member's phone, and the RM enters that code. The old
/// drawn signature here was saved only on the phone and reached nobody.
class AgreementScreen extends ConsumerWidget {
  const AgreementScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final agreement = ref.watch(staffAgreementProvider);

    return DsPage(
      title: 'Agreement',
      subtitle: 'Your agreements with HomeGenny',
      // Opened from an alert there may be nothing to go back to: go home.
      onBack: () => context.canPop() ? context.pop() : context.go(StaffRoutes.home),
      onRefresh: () async => ref.invalidate(staffAgreementProvider),
      body: dsAsyncBody(
        agreement,
        onRetry: () => ref.invalidate(staffAgreementProvider),
        builder: (data) {
          final (icon, label, gradient, line) = switch (data.status) {
            AgreementStatus.signed => (
                Icons.verified_rounded,
                'Signed',
                DsGradientCard.green,
                data.signedAt != null ? 'Signed on ${DateFormatter.day(data.signedAt)}.' : 'Your agreement is signed.',
              ),
            AgreementStatus.pending => (
                Icons.pending_actions_rounded,
                'Waiting for signature',
                DsGradientCard.orange,
                'Your agreement is ready to sign with your Relationship Manager.',
              ),
            AgreementStatus.expired => (
                Icons.event_busy_rounded,
                'Expired',
                DsGradientCard.red,
                'Your Relationship Manager will issue a new agreement.',
              ),
            AgreementStatus.notIssued => (
                Icons.hourglass_top_rounded,
                'Not issued yet',
                DsGradientCard.blue,
                'Your Relationship Manager prepares the agreement once you are selected for work.',
              ),
          };
          return [
            DsGradientCard(
              colors: gradient,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DsGlassPill(label.toUpperCase(), icon: icon),
                        const SizedBox(height: 12),
                        Text(
                          'Employment agreement',
                          style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          line,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 13,
                            height: 1.4,
                            fontWeight: FontWeight.w600,
                            color: Colors.white.withValues(alpha: 0.88),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  const DsFloatingIconTile(icon: Icons.description_rounded),
                ],
              ),
            ),
            if (data.items.isNotEmpty) ...[
              const DsSection('Your agreements'),
              for (final item in data.items) _AgreementRow(item: item),
            ],
            if (data.status != AgreementStatus.signed) ...[
              const DsSection('How signing works'),
              DsStepList(
                steps: [
                  DsStep(
                    title: 'Your RM prepares the agreement',
                    subtitle: 'They go through the terms with you.',
                    state: data.status == AgreementStatus.notIssued ? DsStepState.active : DsStepState.done,
                  ),
                  DsStep(
                    title: 'A code comes to your phone',
                    subtitle: 'By SMS and in this app\'s alerts, when your RM starts the signing.',
                    state: data.status == AgreementStatus.pending ? DsStepState.active : DsStepState.locked,
                    icon: Icons.sms_rounded,
                  ),
                  const DsStep(
                    title: 'Tell the code to your RM',
                    subtitle: 'Only to your RM, in person or on a call. That is your signature.',
                    state: DsStepState.locked,
                    icon: Icons.draw_rounded,
                  ),
                ],
              ),
            ],
          ];
        },
      ),
    );
  }
}

class _AgreementRow extends StatelessWidget {
  const _AgreementRow({required this.item});
  final StaffAgreementItem item;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (item.status) {
      AgreementStatus.signed => ('Signed', AppColors.success),
      AgreementStatus.pending => ('Waiting', AppColors.warning),
      AgreementStatus.expired => ('Expired', AppColors.error),
      AgreementStatus.notIssued => ('Not issued', AppColors.lightTextSecondary),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: dsCardDecoration(),
      child: Row(
        children: [
          const DsIconTile(Icons.description_rounded, size: 40),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.title,
                  style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: AppColors.lightTextPrimary),
                ),
                if (item.signedAt != null)
                  Text(
                    'Signed on ${DateFormatter.day(item.signedAt)}',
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
