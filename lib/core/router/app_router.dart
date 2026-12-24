import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../common/presentation/providers/auth_provider.dart';
import '../../common/presentation/screens/biometric_login_screen.dart';
import '../../common/presentation/screens/forgot_password_screen.dart';
import '../../common/presentation/screens/reset_password_screen.dart';
import '../../common/presentation/screens/change_password_screen.dart';
import '../../common/presentation/screens/login_screen.dart';
import '../../common/presentation/screens/no_internet_screen.dart';
import '../../common/presentation/screens/otp_screen.dart';
import '../../common/presentation/screens/session_expired_screen.dart';
import '../../common/presentation/screens/signup_role_screen.dart';
import '../../common/presentation/screens/splash_screen.dart';
import '../../common/presentation/screens/update_app_screen.dart';
import '../../common/presentation/screens/chat_screen.dart';
import '../../features/staff/presentation/navigation/staff_router.dart';
import '../../features/rm/presentation/navigation/rm_router.dart';
import '../../features/client/presentation/navigation/client_router.dart';
import '../legal/legal_models.dart';
import '../legal/legal_screens.dart';
import '../presentation/screens/error_not_found_screen.dart';
import 'app_routes.dart';
import 'route_helpers.dart';
import '../../common/domain/models/user_role.dart';
import '../../features/staff/presentation/navigation/staff_routes.dart';
import '../../features/client/presentation/navigation/client_routes.dart';
import '../config/app_features.dart';
import '../config/app_update.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

/// Notifies GoRouter to re-run [redirect] on the current location whenever
/// auth state changes, without rebuilding the router itself — rebuilding
/// the GoRouter instance resets its navigation stack back to
/// [AppRoutes.splash], which caused an infinite splash loop every time
/// auth state changed after the initial navigation (e.g. the fetchProfile
/// call following OTP verification).
class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    _subscription = ref.listen<AuthState>(
      authProvider,
      (_, _) => notifyListeners(),
    );
  }

  late final ProviderSubscription<AuthState> _subscription;

  @override
  void dispose() {
    _subscription.close();
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final refreshNotifier = _AuthRouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: AppRoutes.splash,
    debugLogDiagnostics: false,
    refreshListenable: refreshNotifier,
    redirect: (context, state) {
      final authState = ref.read(authProvider);
      final location = state.matchedLocation;
      final isAuthenticated = authState.status == AuthStatus.authenticated;
      final isSessionExpired = authState.status == AuthStatus.sessionExpired;
      final isLoading =
          authState.status == AuthStatus.loading ||
          authState.status == AuthStatus.initial;

      // Below the minimum version: nothing but the update screen (WP1.11).
      final updateBlock = ref.read(appUpdateRequiredProvider);
      if (updateBlock != null && location != AppRoutes.updateApp) {
        final url = updateBlock.url;
        return url != null ? '${AppRoutes.updateApp}?url=${Uri.encodeComponent(url)}' : AppRoutes.updateApp;
      }
      if (location == AppRoutes.updateApp) return null;

      if (location == AppRoutes.splash || isLoading) {
        return null;
      }

      if (isSessionExpired && location != AppRoutes.sessionExpired) {
        return AppRoutes.sessionExpired;
      }

      if (isAuthenticated) {
        if (AppRoutes.authRoutes.contains(location) ||
            location == AppRoutes.splash) {
          return authState.user?.role.dashboardRoute ??
              AppRoutes.clientDashboard;
        }

        // Role-based route guards. BM/ADMIN share the RM dashboard (see
        // `UserRole.dashboardRoute`), so they must be allowed into `/rm`
        // here too — excluding them would bounce them straight back to
        // `/rm/dashboard`, which re-triggers this same guard forever.
        final role = authState.user?.role;
        if (location.startsWith('/rm') &&
            role != UserRole.rm &&
            role != UserRole.bm &&
            role != UserRole.admin) {
          return role?.dashboardRoute;
        }
        if (location.startsWith('/staff') && authState.user?.role != UserRole.staff) {
          return authState.user?.role.dashboardRoute;
        }
        if (location.startsWith('/client') && authState.user?.role != UserRole.client) {
          return authState.user?.role.dashboardRoute;
        }
      }

      // Screens that are switched off (QA WP1.1): never open them, even from an old link.
      if (_switchedOff(location, ref.read(appFeaturesProvider))) {
        return isAuthenticated ? authState.user?.role.dashboardRoute : AppRoutes.login;
      }

      return null;
    },
    routes: [
      fadeRoute(
        path: AppRoutes.splash,
        name: 'splash',
        builder: (context, state) => const SplashScreen(),
      ),
      fadeRoute(
        path: AppRoutes.login,
        name: 'login',
        builder: (context, state) =>
            LoginScreen(initialRole: state.uri.queryParameters['role']),
      ),
      fadeRoute(
        path: AppRoutes.register,
        name: 'register',
        builder: (context, state) {
          final role = state.uri.queryParameters['role'];
          // No register form any more: signing up is the mobile login.
          // `?role=staff|client` pre-selects the role for a new number.
          return LoginScreen(initialRole: role);
        },
      ),
      fadeRoute(
        path: AppRoutes.otp,
        name: 'otp',
        builder: (context, state) {
          final phone = state.uri.queryParameters['phone'] ?? '';
          final role = state.uri.queryParameters['role'];
          return OtpScreen(
            phone: phone,
            role: role == null ? null : UserRole.fromString(role),
          );
        },
      ),
      slideRoute(
        path: AppRoutes.signupRole,
        name: 'signupRole',
        builder: (context, state) {
          final role = state.uri.queryParameters['role'];
          return SignupRoleScreen(
            phone: state.uri.queryParameters['phone'] ?? '',
            initialRole: role == null ? null : UserRole.fromString(role),
          );
        },
      ),
      fadeRoute(
        path: AppRoutes.forgotPassword,
        name: 'forgotPassword',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      fadeRoute(
        path: AppRoutes.resetPassword,
        name: 'resetPassword',
        builder: (context, state) {
          final phone = state.uri.queryParameters['phone'] ?? '';
          return ResetPasswordScreen(phone: phone);
        },
      ),
      fadeRoute(
        path: AppRoutes.changePassword,
        name: 'changePassword',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      fadeRoute(
        path: AppRoutes.biometricLogin,
        name: 'biometricLogin',
        builder: (context, state) => const BiometricLoginScreen(),
      ),
      slideRoute(
        path: AppRoutes.sessionExpired,
        name: 'sessionExpired',
        builder: (context, state) => const SessionExpiredScreen(),
      ),
      slideRoute(
        path: AppRoutes.noInternet,
        name: 'noInternet',
        builder: (context, state) => const NoInternetScreen(),
      ),
      slideRoute(
        path: AppRoutes.updateApp,
        name: 'updateApp',
        builder: (context, state) {
          final updateUrl = state.uri.queryParameters['url'];
          return UpdateAppScreen(updateUrl: updateUrl);
        },
      ),
      slideRoute(
        path: AppRoutes.chat,
        name: 'chat',
        builder: (context, state) {
          final recipientName = state.uri.queryParameters['recipientName'];
          final recipientRole = state.uri.queryParameters['recipientRole'];
          final avatarUrl = state.uri.queryParameters['avatarUrl'];
          return ChatScreen(
            recipientName: recipientName,
            recipientRole: recipientRole,
            avatarUrl: avatarUrl,
          );
        },
      ),
      // "I agree and continue" — Terms + Privacy (client and staff).
      slideRoute(
        path: AppRoutes.consent,
        name: 'consent',
        builder: (context, state) => ConsentScreen(next: state.uri.queryParameters['next']),
      ),
      // One legal text: client-terms | staff-terms | privacy.
      slideRoute(
        path: '${AppRoutes.legalPrefix}/:slug',
        name: 'legal',
        builder: (context, state) => LegalDocumentScreen(
          type: LegalDocType.fromSlug(state.pathParameters['slug'] ?? '') ?? LegalDocType.privacy,
        ),
      ),
      ...staffRoutes,
      // Office screens stay out of the release build (QA R12): office work is on the website.
      if (kDebugMode) ...rmRoutes,
      ...clientRoutes,
    ],
    errorBuilder: (context, state) => ErrorNotFoundScreen(
      message: state.error?.toString() ?? 'Page not found: ${state.uri}',
    ),
  );
});

/// Routes behind an app feature switch (QA WP1.1, D13, D14). All are off
/// until the office turns them on in system settings.
bool _switchedOff(String location, AppFeatures f) {
  bool at(String route) => location == route || location.startsWith('$route/');
  return (!f.chat && at(AppRoutes.chat)) ||
      (!f.taxDeclaration && at(StaffRoutes.taxDeclaration)) ||
      (!f.changePassword && (at(StaffRoutes.settingsPassword) || at(AppRoutes.changePassword))) ||
      (!f.biometricLogin && (at(StaffRoutes.settingsBiometric) || at(AppRoutes.biometricLogin))) ||
      (!f.darkTheme && at(StaffRoutes.settingsTheme)) ||
      (!f.hindi && (at(StaffRoutes.settingsLanguage) || at('${ClientRoutes.settings}/language'))) ||
      (!f.monthlyAttendance && at(StaffRoutes.monthlyAttendance)) ||
      (!f.documentReupload &&
          location.startsWith('${StaffRoutes.documents}/') &&
          location.endsWith('/reupload')) ||
      (!f.payments &&
          (at(ClientRoutes.paymentGateway) ||
              at(ClientRoutes.paymentStatus) ||
              at(ClientRoutes.paymentDetails) ||
              at(ClientRoutes.paymentHistory)));
}
