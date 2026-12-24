import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../legal/legal_screens.dart';
import '../network/network_info.dart';
import '../onboarding/profile_gate.dart';
import 'connectivity_listener.dart';

/// Root wrapper — offline banner and the app-wide reactions to
/// 403 `PROFILE_INCOMPLETE` and 403 `CONSENT_REQUIRED`.
///
/// WP4.5: the offline banner used to float over the top of every screen and
/// hid its header (title, back button). It now takes its own strip at the
/// top and the screen starts below it.
class AppWrapper extends ConsumerWidget {
  const AppWrapper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final offline = ref.watch(connectivityProvider).valueOrNull == false;
    return ConsentGateListener(
      child: ProfileGateListener(
        child: Semantics(
          container: true,
          child: offline
              ? Column(
                  children: [
                    const OfflineBanner(),
                    Expanded(child: MediaQuery.removePadding(context: context, removeTop: true, child: child)),
                  ],
                )
              : child,
        ),
      ),
    );
  }
}
