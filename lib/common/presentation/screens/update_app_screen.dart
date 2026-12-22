import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/config/app_update.dart';
import '../../../core/extensions/context_extensions.dart';
import '../../../core/presentation/widgets/scrollable_fill.dart';
import '../../../core/router/app_routes.dart';
import '../widgets/app_button.dart';
import '../widgets/app_widgets.dart';

/// Blocking "update the app" screen (QA R43 / WP1.11). Shown when this install
/// is below the server's minimum version; the router keeps the user here.
class UpdateAppScreen extends ConsumerWidget {
  const UpdateAppScreen({super.key, this.updateUrl});

  final String? updateUrl;

  Future<void> _open(BuildContext context) async {
    final url = updateUrl;
    final uri = url == null ? null : Uri.tryParse(url);
    final opened = uri != null && await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the download page. Please ask your Relationship Manager for the new app.')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: ScrollableFill(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Spacer(),
                StatusIllustration(
                  icon: Icons.system_update_alt_rounded,
                  title: l10n.updateAppTitle,
                  message: updateUrl == null
                      ? '${l10n.updateAppMessage} Please ask your Relationship Manager for the new app.'
                      : l10n.updateAppMessage,
                  iconColor: context.colors.secondary,
                ),
                const Spacer(),
                if (updateUrl != null)
                  AppButton(
                    label: l10n.updateNow,
                    onPressed: () => _open(context),
                    icon: Icons.download_rounded,
                  ),
                if (kDebugMode) ...[
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: () {
                      ref.read(appUpdateRequiredProvider.notifier).state = null;
                      context.go(AppRoutes.login);
                    },
                    child: const Text('Skip (debug build only)'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
