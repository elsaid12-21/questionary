import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Events the auth subsystem can emit to the rest of the app.
enum AuthEvent {
  /// The session is no longer recoverable (refresh failed). Listeners
  /// should clear local auth state and route to /login.
  expired,
}

/// One-way notification channel used to break the otherwise-circular
/// dependency between the Dio interceptor and `AuthController`.
///
/// `dioProvider` only `emit`s — it never reads the controller. The
/// controller subscribes via `events`.
class AuthEventBus {
  AuthEventBus();

  final _controller = StreamController<AuthEvent>.broadcast();

  Stream<AuthEvent> get events => _controller.stream;

  void emitAuthExpired() => _controller.add(AuthEvent.expired);

  void dispose() => _controller.close();
}

final authEventBusProvider = Provider<AuthEventBus>((ref) {
  final bus = AuthEventBus();
  ref.onDispose(bus.dispose);
  return bus;
});
