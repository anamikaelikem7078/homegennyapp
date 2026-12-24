import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/extensions/context_extensions.dart';
import '../../../../../core/utils/date_formatter.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/client_models.dart';
import '../../navigation/client_routes.dart';
import '../../providers/client_providers.dart';
import '../../widgets/client_scaffold.dart';

/// Raise complaint form.
class ClientRaiseComplaintScreen extends ConsumerStatefulWidget {
  const ClientRaiseComplaintScreen({super.key});

  @override
  ConsumerState<ClientRaiseComplaintScreen> createState() => _ClientRaiseComplaintScreenState();
}

class _ClientRaiseComplaintScreenState extends ConsumerState<ClientRaiseComplaintScreen> {
  final _description = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_description.text.trim().isEmpty) {
      context.showDsSnackBar(context.l10n.pleaseDescribeIssue, type: DsSnackBarType.warning);
      return;
    }
    setState(() => _loading = true);
    final result = await ref.read(clientRepositoryProvider).raiseComplaint(
          subject: 'Support Request',
          description: _description.text,
        );
    if (!mounted) return;
    setState(() => _loading = false);
    result.fold(
      onSuccess: (_) {
        ref.invalidate(clientComplaintsProvider);
        context.showDsSnackBar(context.l10n.issueSubmittedSuccess, type: DsSnackBarType.success);
        // Replace the form so back from the history goes where the client
        // came from (`go` emptied the stack and left back with nothing).
        context.pushReplacement(ClientRoutes.complaintHistory);
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;

    return DsPage(
      title: 'Report an issue',
      onBack: () => context.canPop() ? context.pop() : context.go(ClientRoutes.dashboard),
      actions: [
        DsPageAction(
          icon: Icons.history_rounded,
          tooltip: l10n.complaintHistoryTitle,
          onPressed: () => context.push(ClientRoutes.complaintHistory),
        ),
      ],
      bottom: DsGradientButton(
        label: l10n.submitIssue,
        icon: Icons.send_rounded,
        isLoading: _loading,
        onPressed: _loading ? null : _submit,
      ),
      body: [
        DsGradientCard(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.experienceIssue,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 21,
                        height: 1.2,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      l10n.supportTeamDesc,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                        color: Colors.white.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              const DsFloatingIconTile(icon: Icons.support_agent_rounded),
            ],
          ),
        ),
        DsSection(l10n.describeIssue),
        DsLabeledField(
          label: 'What happened?',
          controller: _description,
          icon: Icons.edit_note_rounded,
          hint: l10n.detailProblemHint,
          maxLines: 5,
          minLines: 4,
          textCapitalization: TextCapitalization.sentences,
        ),
      ],
    );
  }
}

/// Complaint history.
class ClientComplaintHistoryScreen extends ConsumerWidget {
  const ClientComplaintHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final complaints = ref.watch(clientComplaintsProvider);
    final l10n = context.l10n;

    return DsPage(
      title: l10n.complaintHistoryTitle,
      onBack: () => context.canPop() ? context.pop() : context.go(ClientRoutes.dashboard),
      onRefresh: () async => ref.invalidate(clientComplaintsProvider),
      bottom: DsGradientButton(
        label: l10n.newComplaintBtn,
        icon: Icons.add_rounded,
        onPressed: () => context.push(ClientRoutes.complaintRaise),
      ),
      body: dsAsyncBody(
        complaints,
        onRetry: () => ref.invalidate(clientComplaintsProvider),
        builder: (list) {
          final open = list
              .where((c) =>
                  c.status == ClientComplaintStatus.open || c.status == ClientComplaintStatus.inProgress)
              .length;
          return [
            DsGradientCard(
              child: Row(
                children: [
                  Expanded(child: DsGlassStat(value: '${list.length}', label: 'Total', icon: Icons.forum_rounded)),
                  const SizedBox(width: 10),
                  Expanded(child: DsGlassStat(value: '$open', label: 'Open', icon: Icons.pending_rounded)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: DsGlassStat(
                      value: '${list.length - open}',
                      label: 'Closed',
                      icon: Icons.task_alt_rounded,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            if (list.isEmpty)
              DsEmptyBlock(
                icon: Icons.sentiment_satisfied_alt_rounded,
                color: AppColors.success,
                title: 'No complaints',
                message: l10n.noComplaintsFound,
              )
            else
              for (final c in list) _ComplaintCard(complaint: c),
          ];
        },
      ),
    );
  }
}

class _ComplaintCard extends StatelessWidget {
  const _ComplaintCard({required this.complaint});
  final ClientComplaint complaint;

  @override
  Widget build(BuildContext context) {
    final c = complaint;
    final (color, icon) = switch (c.status) {
      ClientComplaintStatus.resolved => (AppColors.success, Icons.check_circle_rounded),
      ClientComplaintStatus.closed => (AppColors.lightTextSecondary, Icons.lock_rounded),
      ClientComplaintStatus.inProgress => (AppColors.primary, Icons.autorenew_rounded),
      ClientComplaintStatus.open => (AppColors.warning, Icons.schedule_rounded),
    };
    final ref = c.id.hashCode.abs().toString().padLeft(4, '0').substring(0, 4);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: dsCardDecoration(),
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 5, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            c.subject,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              color: AppColors.lightTextPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        DsPill(clientComplaintStatusLabel(c.status), color: color, icon: icon),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${DateFormatter.day(c.createdAt)} · ${context.l10n.ref(ref)}',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.lightTextSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      c.description,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        height: 1.5,
                        color: const Color(0xFF374151),
                      ),
                    ),
                    if (c.imageCount > 0) ...[
                      const SizedBox(height: 10),
                      DsPill('${c.imageCount} attachments', color: AppColors.iconAccent, icon: Icons.attach_file_rounded),
                    ],
                    if (c.resolution != null && c.resolution!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DsNote(
                        tone: DsNoteTone.success,
                        title: context.l10n.resolutionDetails,
                        text: c.resolution!,
                      ),
                    ],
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
