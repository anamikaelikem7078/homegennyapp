import 'package:flutter/material.dart';

import '../legal/legal_screens.dart';
import '../onboarding/profile_gate.dart';
import 'connectivity_listener.dart';

/// Root wrapper — offline banner overlay and the app-wide reactions to
/// 403 `PROFILE_INCOMPLETE` and 403 `CONSENT_REQUIRED`.
class AppWrapper extends StatelessWidget {
  const AppWrapper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ConsentGateListener(
      child: ProfileGateListener(
        child: Semantics(
          container: true,
          child: Stack(
            fit: StackFit.expand,
            children: [
              child,
              const Positioned(top: 0, left: 0, right: 0, child: OfflineBanner()),
            ],
          ),
        ),
      ),
    );
  }
}
