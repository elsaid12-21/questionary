import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/network/auth_event_bus.dart';
import '../../../core/network/dio_client.dart';
import '../data/auth_repository.dart';

/// Lifecycle of the authentication flow. The router uses this to decide
/// where to send the user; the splash screen waits for `unknown` to resolve.
enum AuthStatus { unknown, authenticated, unauthenticated }

class AuthState {
  const AuthState({
    this.status = AuthStatus.unknown,
    this.user,
    this.isLoading = false,
    this.error,
    this.successMessage,
  });

  /// Initial bootstrap state — tokens not yet read from secure storage.
  factory AuthState.unknown() => const AuthState();

  final AuthStatus status;
  final AuthUser? user;

  /// True while a login/register/logout call is in flight.
  final bool isLoading;

  /// Most recent error message — already user-friendly (parsed via
  /// `ApiException`). Cleared on the next mutation.
  final String? error;

  /// Optional success banner (e.g. "Account created — please log in").
  final String? successMessage;

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool? isLoading,
    String? error,
    String? successMessage,
    bool clearError = false,
    bool clearSuccess = false,
    bool clearUser = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      successMessage:
          clearSuccess ? null : (successMessage ?? this.successMessage),
    );
  }
}

/// Concrete `AuthRepository` provider — bound to the configured Dio +
/// secure storage.
final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return DioAuthRepository(
    api: ref.watch(authApiProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

class AuthController extends StateNotifier<AuthState> {
  AuthController(this._repo, AuthEventBus bus) : super(AuthState.unknown()) {
    // Listen for "session expired" notifications from the Dio interceptor.
    _busSub = bus.events.listen((event) {
      if (event == AuthEvent.expired) onAuthExpired();
    });
    // Kick off bootstrap immediately so the splash screen has something to
    // wait on. Failures here fall back to "unauthenticated" silently.
    _bootstrap();
  }

  final AuthRepository _repo;
  StreamSubscription<AuthEvent>? _busSub;

  /// Minimum time to keep the splash visible before transitioning, so the
  /// logo / gradient animations have time to play.
  static const _minBootstrapDuration = Duration(milliseconds: 1400);

  Future<void> _bootstrap() async {
    final stopwatch = Stopwatch()..start();
    AuthUser? user;
    try {
      user = await _repo.restoreSession();
    } catch (_) {
      user = null;
    }
    final remaining = _minBootstrapDuration - stopwatch.elapsed;
    if (remaining > Duration.zero) {
      await Future<void>.delayed(remaining);
    }
    if (!mounted) return;
    if (user != null) {
      state = state.copyWith(
        user: user,
        status: AuthStatus.authenticated,
        clearError: true,
      );
    } else {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
    }
  }

  /// Manually re-run the bootstrap (e.g. after restoring from background).
  Future<void> refreshBootstrap() => _bootstrap();

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final user = await _repo.login(email: email, password: password);
      state = state.copyWith(
        user: user,
        status: AuthStatus.authenticated,
        isLoading: false,
        clearError: true,
      );
      return true;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ApiException.from(e).message,
      );
      return false;
    }
  }

  /// Returns the [AuthSignupResult] on success so the UI can react to the
  /// "needs email confirmation" branch. Returns `null` on failure (the
  /// error is set on state).
  Future<AuthSignupResult?> register({
    required String email,
    required String password,
    required String username,
  }) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final result = await _repo.register(
        email: email,
        password: password,
        username: username,
      );
      if (result.needsEmailConfirmation) {
        // Stay unauthenticated — the UI will show a success banner and
        // route to /login.
        state = state.copyWith(
          isLoading: false,
          status: AuthStatus.unauthenticated,
          clearUser: true,
          successMessage:
              'Account created. Please check your email to verify your address, then sign in.',
        );
      } else {
        state = state.copyWith(
          user: result.user,
          status: AuthStatus.authenticated,
          isLoading: false,
          clearError: true,
        );
      }
      return result;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ApiException.from(e).message,
      );
      return null;
    }
  }

  Future<void> logout() async {
    await _repo.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  /// Triggers a password-reset email via Supabase.
  /// Returns the user-facing status message on success, or `null` on
  /// failure (with `error` populated on state).
  Future<String?> requestPasswordReset({required String email}) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      clearSuccess: true,
    );
    try {
      final message = await _repo.requestPasswordReset(email: email);
      state = state.copyWith(
        isLoading: false,
        successMessage: message,
      );
      return message;
    } on ApiException catch (e) {
      state = state.copyWith(isLoading: false, error: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: ApiException.from(e).message,
      );
      return null;
    }
  }

  /// Called via [AuthEventBus] when the Dio interceptor's refresh fails.
  /// Clears in-memory state so the router can redirect to /login.
  void onAuthExpired() {
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
      error: 'Your session has expired. Please sign in again.',
    );
  }

  /// Clear any banner currently being displayed (used after the message has
  /// been surfaced to the user).
  void clearMessages() {
    state = state.copyWith(clearError: true, clearSuccess: true);
  }

  @override
  void dispose() {
    _busSub?.cancel();
    super.dispose();
  }
}

final authControllerProvider =
    StateNotifierProvider<AuthController, AuthState>((ref) {
  return AuthController(
    ref.watch(authRepositoryProvider),
    ref.watch(authEventBusProvider),
  );
});
