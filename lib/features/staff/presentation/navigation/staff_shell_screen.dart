import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../common/presentation/providers/auth_provider.dart';
import '../../../../design_system/widgets/layout/ds_role_layout.dart';
import '../../../../core/network/network_info.dart';
import '../../../../design_system/design_system.dart';
import '../../data/services/location_sharing_service.dart';
import '../../data/services/offline_checkin_queue.dart';
import '../providers/staff_providers.dart';
import '../screens/attendance/location_consent.dart';

/// Staff shell with bottom navigation (tablet uses rail).
class StaffShellScreen extends ConsumerStatefulWidget {
  const StaffShellScreen({super.key, required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  static const _items = [
    DsBottomNavItem(
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      label: 'Home',
    ),
    DsBottomNavItem(
      icon: Icons.timeline_outlined,
      selectedIcon: Icons.timeline_rounded,
      label: 'Pipeline',
    ),
    DsBottomNavItem(
      icon: Icons.fingerprint_outlined,
      selectedIcon: Icons.fingerprint_rounded,
      label: 'Attendance',
    ),

    DsBottomNavItem(
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      label: 'Profile',
    ),
  ];

  @override
  ConsumerState<StaffShellScreen> createState() => _StaffShellScreenState();
}

class _StaffShellScreenState extends ConsumerState<StaffShellScreen> with WidgetsBindingObserver {
  bool _inBackground = false;

  /// WP4.4: what the office changes (a quiz date, a placement, a reviewed
  /// video) shows up when the app comes back to the front or a tab is opened,
  /// instead of only after pull-to-refresh.
  void _refreshTab(int index) {
    switch (index) {
      case 0:
        ref.invalidate(staffDashboardProvider);
        ref.invalidate(staffPlacementsTodayProvider);
        ref.invalidate(staffTrainingHomeProvider);
        ref.invalidate(staffTasksProvider);
      case 1:
        ref.invalidate(staffPipelineProvider);
      case 2:
        ref.invalidate(staffTodayAttendanceProvider);
        ref.invalidate(staffPlacementsTodayProvider);
        ref.invalidate(staffAttendanceHistoryProvider);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) _inBackground = true;
    if (state == AppLifecycleState.resumed && _inBackground) {
      _inBackground = false;
      _refreshTab(widget.navigationShell.currentIndex);
      _sendOfflineCheckIn();
    }
  }

  /// WP4.6: a check-in saved with no signal goes out as soon as it can.
  Future<void> _sendOfflineCheckIn() async {
    final queue = ref.read(offlineCheckInQueueProvider);
    if (queue.pending == null) return;
    final r = await queue.send();
    if (!mounted) return;
    if (r == OfflineSendResult.sent) {
      _refreshTab(0);
      _refreshTab(2);
      context.showDsSnackBar('Your saved check-in was sent. Your RM will review it.', type: DsSnackBarType.success);
      if (hasLocationSharingConsent(ref)) ref.read(locationSharingServiceProvider).resumeIfCheckedIn();
    } else if (r == OfflineSendResult.refused) {
      final why = queue.takeRefusal();
      context.showDsSnackBar('Your saved check-in could not be sent: ${why ?? 'please check in again.'}', type: DsSnackBarType.error);
    }
  }

  @override
  void didUpdateWidget(covariant StaffShellScreen old) {
    super.didUpdateWidget(old);
    if (old.navigationShell.currentIndex != widget.navigationShell.currentIndex) {
      _refreshTab(widget.navigationShell.currentIndex);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // After an app restart mid-shift, pick location sharing back up.
    if (hasLocationSharingConsent(ref)) {
      ref.read(locationSharingServiceProvider).resumeIfCheckedIn();
    }
    // WP4.6: send a saved offline check-in now, and again when the network returns.
    Future.microtask(_sendOfflineCheckIn);
    ref.listenManual(connectivityProvider, (prev, next) {
      if (next.valueOrNull == true && prev?.valueOrNull != true) _sendOfflineCheckIn();
    });
    // Never keep sharing after logout.
    ref.listenManual(authProvider, (_, next) {
      if (next.status == AuthStatus.unauthenticated) ref.read(locationSharingServiceProvider).stop();
    });
  }

  @override
  Widget build(BuildContext context) {
    return DsRoleShellScreen(
      navigationShell: widget.navigationShell,
      items: StaffShellScreen._items,
    );
  }
}
