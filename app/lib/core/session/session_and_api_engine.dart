import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum AppUserRole { senior, proche, admin }

class AuthSessionState {
  const AuthSessionState({
    required this.isAuthenticated,
    this.userId,
    this.role,
    this.disclaimerAccepted = false,
  });

  const AuthSessionState.unauthenticated()
      : isAuthenticated = false,
        userId = null,
        role = null,
        disclaimerAccepted = false;

  final bool isAuthenticated;
  final String? userId;
  final AppUserRole? role;
  final bool disclaimerAccepted;
}

/// Deep Engine 1: SessionAndApiEngine (Dio client pointing to :8080 backend or :8081 OpenAPI mock server).
class SessionAndApiEngine {
  SessionAndApiEngine({String? baseUrl})
      : dio = Dio(
          BaseOptions(
            baseUrl: baseUrl ??
                const String.fromEnvironment(
                  'API_BASE_URL',
                  defaultValue: 'http://localhost:8080',
                ),
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 15),
          ),
        );

  final Dio dio;
}

final Provider<SessionAndApiEngine> sessionAndApiEngineProvider = Provider<SessionAndApiEngine>(
  (Ref ref) => SessionAndApiEngine(),
);

final StateProvider<AuthSessionState> authSessionStateProvider = StateProvider<AuthSessionState>(
  (Ref ref) => const AuthSessionState.unauthenticated(),
);
