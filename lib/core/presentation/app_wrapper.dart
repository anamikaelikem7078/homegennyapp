import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../network/network_info.dart';
import '../onboarding/profile_gate.dart';
import 'connectivity_listener.dart';

/// Root wrapper — offline banner and the app-wide reaction to
/// 403 `PROFILE_INCOMPLETE`.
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
    return ProfileGateListener(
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
    );
  }
}
