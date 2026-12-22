import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/constants/api_constants.dart';
import '../../../core/di/injection.dart';
import '../../../core/exceptions/exception_handler.dart';
import '../../../core/network/api_service.dart';
import '../../../core/utils/date_formatter.dart';
import '../../../core/utils/result.dart';
import '../../../design_system/design_system.dart';

/// The signed-in person's own account deletion request (QA R42 / WP1.12).
class MyAccountDeletion {
  const MyAccountDeletion({required this.id, required this.status, this.requestedAt, this.decisionNote});

  final String id;

  /// PENDING, COMPLETED, REJECTED or CANCELLED.
  final String status;
  final String? requestedAt;
  final String? decisionNote;

  bool get isOpen => status == 'PENDING';

  static MyAccountDeletion? fromJson(Map<String, dynamic> json) {
    final r = json['request'];
    if (r is! Map<String, dynamic>) return null;
    return MyAccountDeletion(
      id: r['id'] as String? ?? '',
      status: (r['status'] as String? ?? '').toUpperCase(),
      requestedAt: r['requested_at'] as String?,
      decisionNote: r['decision_note'] as String?,
    );
  }
}

class AccountDeletionApi extends BaseRemoteDataSource {
  AccountDeletionApi(super.dio);

  Future<Result<T>> _guard<T>(Future<T> Function() call) async {
    try {
      return Success(await call());
    } catch (e, st) {
      return Error(ExceptionHandler.handle(e, st));
    }
  }

  Future<Result<MyAccountDeletion?>> mine() =>
      _guard(() async => MyAccountDeletion.fromJson(await getJson(ApiConstants.myAccountDeletion)));

  Future<Result<MyAccountDeletion?>> request(String reason) => _guard(() async => MyAccountDeletion.fromJson(
        await postJson(ApiConstants.myAccountDeletion, data: {if (reason.isNotEmpty) 'reason': reason}),
      ));

  Future<Result<MyAccountDeletion?>> withdraw() =>
      _guard(() async => MyAccountDeletion.fromJson(await deleteJson(ApiConstants.myAccountDeletion)));
}

final accountDeletionApiProvider = Provider<AccountDeletionApi>((ref) => AccountDeletionApi(ref.watch(dioClientProvider)));

final myAccountDeletionProvider = FutureProvider.autoDispose<MyAccountDeletion?>((ref) async {
  final r = await ref.watch(accountDeletionApiProvider).mine();
  return r.fold(onSuccess: (v) => v, onError: (f) => throw Exception(f.message));
});

/// Opens the privacy policy on the website.
Future<void> openPrivacyPolicy(BuildContext context) async {
  final ok = await launchUrl(Uri.parse(ApiConstants.privacyPolicyUrl), mode: LaunchMode.externalApplication)
      .catchError((_) => false);
  if (!ok && context.mounted) {
    context.showDsSnackBar('Could not open ${ApiConstants.privacyPolicyUrl}', type: DsSnackBarType.error);
  }
}

/// "Delete my account" for families and staff. The request goes to the office
/// (HR / Admin), who check for open work and money owed, then delete the
/// personal profile. Records the law requires are kept.
class AccountDeletionCard extends ConsumerStatefulWidget {
  const AccountDeletionCard({super.key});

  @override
  ConsumerState<AccountDeletionCard> createState() => _AccountDeletionCardState();
}

class _AccountDeletionCardState extends ConsumerState<AccountDeletionCard> {
  bool _busy = false;

  Future<void> _ask() async {
    // The dialog owns its text box, so nothing is disposed while it closes.
    final text = await showDialog<String>(context: context, builder: (_) => const _DeleteDialog());
    if (text == null || !mounted) return;
    setState(() => _busy = true);
    final r = await ref.read(accountDeletionApiProvider).request(text);
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      onSuccess: (_) {
        ref.invalidate(myAccountDeletionProvider);
        context.showDsSnackBar('Request sent. Our team will contact you on your phone number.', type: DsSnackBarType.success);
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  Future<void> _withdraw() async {
    final ok = await DsConfirmationDialog.show(
      context: context,
      title: 'Withdraw the request?',
      message: 'Your account stays as it is.',
      confirmLabel: 'Withdraw',
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    final r = await ref.read(accountDeletionApiProvider).withdraw();
    if (!mounted) return;
    setState(() => _busy = false);
    r.fold(
      onSuccess: (_) {
        ref.invalidate(myAccountDeletionProvider);
        context.showDsSnackBar('Request withdrawn', type: DsSnackBarType.success);
      },
      onError: (f) => context.showDsSnackBar(f.message, type: DsSnackBarType.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mine = ref.watch(myAccountDeletionProvider);
    final open = mine.valueOrNull?.isOpen == true;
    final last = mine.valueOrNull;

    final String line;
    if (open) {
      line = 'Request sent on ${DateFormatter.day(last!.requestedAt)}. Our team will contact you on your phone number.';
    } else if (last?.status == 'REJECTED' && (last?.decisionNote ?? '').isNotEmpty) {
      line = 'Your last request was not completed: ${last!.decisionNote}';
    } else {
      line = 'Ask us to delete your account and personal details.';
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.error.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: AppColors.error.withValues(alpha: 0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const DsIconTile(Icons.person_off_rounded, color: AppColors.error, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      open ? 'Deletion requested' : 'Delete account',
                      style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w800, color: AppColors.error),
                    ),
                    Text(
                      line,
                      style: GoogleFonts.plusJakartaSans(fontSize: 12.5, height: 1.4, color: AppColors.lightTextSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (mine.isLoading)
            const Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2)))
          else if (open)
            DsOutlineButton(
              label: 'Withdraw request',
              icon: Icons.undo_rounded,
              onPressed: _busy ? null : _withdraw,
            )
          else
            DsOutlineButton(
              label: 'Delete my account',
              color: AppColors.error,
              icon: Icons.delete_forever_rounded,
              onPressed: _busy ? null : _ask,
            ),
        ],
      ),
    );
  }
}

/// Asks for confirmation and an optional reason; pops the reason ('' when
/// none) or null when the person keeps the account.
class _DeleteDialog extends StatefulWidget {
  const _DeleteDialog();

  @override
  State<_DeleteDialog> createState() => _DeleteDialogState();
}

class _DeleteDialogState extends State<_DeleteDialog> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete your account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Our team will check that no work or payment is still open, then delete your profile, '
              'phone number, address and documents. You will not be able to sign in again.\n\n'
              'Invoices, salary and attendance records are kept for the period the law requires.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _reason,
              maxLines: 3,
              minLines: 2,
              decoration: const InputDecoration(labelText: 'Reason (optional)', border: OutlineInputBorder()),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Keep my account')),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_reason.text.trim()),
          style: TextButton.styleFrom(foregroundColor: AppColors.error),
          child: const Text('Send request'),
        ),
      ],
    );
  }
}
