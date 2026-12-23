import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/auth/logout_hooks.dart';
import '../../../core/auth/session_event_bus.dart';
import '../../../core/di/injection.dart';
import '../../../core/utils/result.dart';
import '../../domain/models/user_model.dart';
import '../../domain/models/user_role.dart';
import '../../domain/repositories/auth_repository.dart';

/// Global authentication state.
enum AuthStatus {
  initial,
  loading,
  authenticated,
  unauthenticated,
  sessionExpired,
}

class AuthState {
  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.errorMessage,
  });

  final AuthStatus status;
  final UserModel? user;
  final String? errorMessage;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    String? errorMessage,
    bool clearUser = false,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier(this._repository) : super(const AuthState()) {
    // See `SessionEventBus` — `AuthInterceptor` reports a hard 401 through
    // this dependency-free bus rather than reading `authProvider` directly,
    // since the interceptor sits underneath this provider in the DI graph
    // and a direct reference back up to it closes that graph into a cycle.
    _sessionExpiredSub = SessionEventBus.instance.onSessionExpired.listen(
      (_) => setSessionExpired(),
    );
  }

  final AuthRepository _repository;
  late final StreamSubscription<void> _sessionExpiredSub;

  @override
  void dispose() {
    _sessionExpiredSub.cancel();
    super.dispose();
  }

  Future<void> checkSession() async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    final hasSession = await _repository.hasValidSession();
    if (!hasSession) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
      return;
    }

    final cachedUser = await _repository.getCachedUser();
    // A session from an older build that let office logins in (QA R12):
    // office work is on the website, so sign out.
    if (cachedUser != null && cachedUser.role.isOffice && !kDebugMode) {
      await logout();
      return;
    }
    if (cachedUser != null) {
      state = AuthState(
        status: AuthStatus.authenticated,
        user: cachedUser,
      );
      return;
    }

    await fetchProfile();
  }

  Future<bool> fetchProfile() async {
    final result = await _repository.getUserProfile();
    return result.fold(
      onSuccess: (user) {
        state = AuthState(status: AuthStatus.authenticated, user: user);
        return true;
      },
      onError: (failure) {
        state = AuthState(
          status: AuthStatus.sessionExpired,
          errorMessage: failure.message,
        );
        return false;
      },
    );
  }

  void setAuthenticated(UserModel user) {
    state = AuthState(status: AuthStatus.authenticated, user: user);
  }

  void setSessionExpired() {
    // Only a signed-in session can expire. After a logout, screens still open
    // underneath keep asking with the old token and get 401s; each one used to
    // send the app back to "Session expired", then to login, and round again.
    if (state.status != AuthStatus.authenticated) return;
    state = const AuthState(status: AuthStatus.sessionExpired);
  }

  Future<void> logout() async {
    // While the token is still valid: e.g. remove this device's push token.
    await LogoutHooks.run();
    await _repository.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  return AuthNotifier(ref.watch(authRepositoryProvider));
});

final userRoleProvider = Provider<UserRole?>((ref) {
  return ref.watch(authProvider).user?.role;
});
