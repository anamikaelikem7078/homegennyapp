import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../../core/utils/currency_formatter.dart';
import '../../../../../design_system/design_system.dart';
import '../../../domain/models/staff_models.dart';
import '../../navigation/staff_routes.dart';
import '../../providers/staff_providers.dart';

void _back(BuildContext context, String fallback) =>
    context.canPop() ? context.pop() : context.go(fallback);

/// "8 May 2024" from an ISO date, or the text as sent if it isn't one.
String _date(String iso) {
  final d = DateTime.tryParse(iso);
  return d == null ? iso : DateFormat('d MMM yyyy').format(d.toLocal());
}

/// Advance balance, the "Ask for an advance" button and the list.
class StaffAdvancesScreen extends ConsumerWidget {
  const StaffAdvancesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advances = ref.watch(staffAdvancesProvider);
    final a = advances.valueOrNull;

    return DsPage(
      title: 'Advance',
      subtitle: 'Money taken early from your salary',
      onBack: () => _back(context, StaffRoutes.salary),
      onRefresh: () async => ref.invalidate(staffAdvancesProvider),
      bottom: a == null
          ? null
          : DsGradientButton(
              label: 'Ask for an advance',
              icon: Icons.add_rounded,
              onPressed: a.canRequest ? () => context.push(StaffRoutes.advanceRequest) : null,
            ),
      body: dsAsyncBody(
        advances,
        onRetry: () => ref.invalidate(staffAdvancesProvider),
        builder: (a) => [
          DsGradientCard(
            child: Row(
              children: [
                Expanded(
                  child: DsGlassStat(
                    value: CurrencyFormatter.inr(a.balance),
                    label: 'Still to be recovered',
                    icon: Icons.account_balance_wallet_rounded,
                  ),
                ),
              ],
            ),
          ),
          if (!a.canRequest) ...[
            const SizedBox(height: 14),
            const DsNote(
              tone: DsNoteTone.warning,
              text: 'You have an advance open. You can ask for another once it is closed.',
            ),
          ],
          const DsSection('Your advances'),
          if (a.items.isEmpty)
            const DsEmptyBlock(
              icon: Icons.account_balance_wallet_rounded,
              title: 'No advances yet',
              message: 'Advances you ask for appear here.',
            )
          else
            for (final item in a.items) _AdvanceCard(advance: item),
        ],
      ),
    );
  }
}

class _AdvanceCard extends StatelessWidget {
  const _AdvanceCard({required this.advance});
  final StaffAdvance advance;

  (String, Color) get _status => switch (advance.status) {
        'PENDING' => ('Waiting for approval', AppColors.warning),
        'APPROVED' => ('Approved, payment on the way', AppColors.primary),
        'PAID' => ('Paid', AppColors.success),
        'REJECTED' => ('Not approved', AppColors.error),
        'CANCELLED' => ('Cancelled', AppColors.error),
        final other => (other, AppColors.primary),
      };

  @override
  Widget build(BuildContext context) {
    final a = advance;
    final (statusText, statusColor) = _status;
    final closed = a.status == 'REJECTED' || a.status == 'CANCELLED';
    final lines = [
      if (a.reason != null && a.reason!.isNotEmpty) ('Reason', a.reason!),
      if (a.instalments > 1) ('Instalments', '${a.instalments} months'),
      if (a.createdAt != null) ('Asked on', _date(a.createdAt!)),
      if (a.status == 'PAID') ...[
        if (a.paidAt != null) ('Paid on', _date(a.paidAt!)),
        if (a.payoutMode != null) ('Paid by', a.payoutMode!),
        if (a.payoutRef != null) ('Reference', a.payoutRef!),
        ('Recovered', CurrencyFormatter.inr(a.recovered)),
        ('Left to recover', CurrencyFormatter.inr(a.leftToRecover)),
        if (a.writtenOff > 0) ('Written off', CurrencyFormatter.inr(a.writtenOff)),
      ],
      if (closed && a.closeReason != null && a.closeReason!.isNotEmpty) ('Why', a.closeReason!),
    ];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: dsCardDecoration(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              a.capExempt ? 'Earned wages' : 'Advance',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.lightTextSecondary,
              ),
            ),
            Text(
              CurrencyFormatter.inr(a.amount),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.lightTextPrimary,
              ),
            ),
            const SizedBox(height: 6),
            DsPill(statusText, color: statusColor),
            for (final (label, value) in lines)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.lightTextSecondary),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        value,
                        textAlign: TextAlign.right,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.lightTextPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The form behind "Ask for an advance".
class StaffAdvanceRequestScreen extends ConsumerStatefulWidget {
  const StaffAdvanceRequestScreen({super.key});

  @override
  ConsumerState<StaffAdvanceRequestScreen> createState() => _StaffAdvanceRequestScreenState();
}

class _StaffAdvanceRequestScreenState extends ConsumerState<StaffAdvanceRequestScreen> {
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  int _instalments = 1;
  bool _saving = false;

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final amount = double.tryParse(_amountController.text.trim()) ?? 0;
    final reason = _reasonController.text.trim();
    if (amount <= 0 || reason.isEmpty) {
      context.showDsSnackBar('Enter the amount and the reason', type: DsSnackBarType.warning);
      return;
    }
    setState(() => _saving = true);
    final result = await ref.read(staffRepositoryProvider).requestAdvance(
          amount: amount,
          reason: reason,
          instalments: _instalments,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold(
      onSuccess: (_) {
        ref.invalidate(staffAdvancesProvider);
        context.showDsSnackBar('Request sent for approval', type: DsSnackBarType.success);
        _back(context, StaffRoutes.advances);
      },
      // The limits are the server's to check; its message is shown as it is.
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final maxAmount = ref.watch(staffAdvancesProvider).valueOrNull?.maxAmount ?? 0;

    return DsPage(
      title: 'Ask for an advance',
      onBack: () => _back(context, StaffRoutes.advances),
      bottom: DsGradientButton(
        label: 'Send request',
        icon: Icons.send_rounded,
        isLoading: _saving,
        onPressed: _saving ? null : _submit,
      ),
      body: [
        DsLabeledField(
          label: 'Amount (₹)',
          controller: _amountController,
          icon: Icons.currency_rupee_rounded,
          hint: maxAmount > 0 ? 'Up to ${CurrencyFormatter.inr(maxAmount)}' : null,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        ),
        const SizedBox(height: 14),
        DsLabeledField(
          label: 'Reason',
          controller: _reasonController,
          icon: Icons.edit_note_rounded,
          hint: 'e.g. School fees',
          textCapitalization: TextCapitalization.sentences,
        ),
        const DsSection('Pay back over'),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final n in const [1, 2, 3])
              DsChoiceChip(
                label: n == 1 ? '1 month' : '$n months',
                selected: _instalments == n,
                onTap: () => setState(() => _instalments = n),
              ),
          ],
        ),
        const SizedBox(height: 14),
        const DsNote(
          text: 'This will be taken from your salary. Each month at most half of your salary is taken; '
              'anything left moves to the next month.',
        ),
      ],
    );
  }
}
