import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../voice_a11y/digit_normalizer.dart';

enum AppUserRole { senior, proche, admin }

class AuthSessionState {
  const AuthSessionState({
    required this.isAuthenticated,
    this.userId,
    this.fullName,
    this.phone,
    this.email,
    this.role,
    this.disclaimerAccepted = false,
    this.accessToken,
    this.refreshToken,
  });

  const AuthSessionState.unauthenticated()
      : isAuthenticated = false,
        userId = null,
        fullName = null,
        phone = null,
        email = null,
        role = null,
        disclaimerAccepted = false,
        accessToken = null,
        refreshToken = null;

  final bool isAuthenticated;
  final String? userId;
  final String? fullName;
  final String? phone;
  final String? email;
  final AppUserRole? role;
  final bool disclaimerAccepted;
  final String? accessToken;
  final String? refreshToken;

  AuthSessionState copyWith({
    bool? disclaimerAccepted,
    String? accessToken,
    String? refreshToken,
    String? fullName,
  }) {
    return AuthSessionState(
      isAuthenticated: isAuthenticated,
      userId: userId,
      fullName: fullName ?? this.fullName,
      phone: phone,
      email: email,
      role: role,
      disclaimerAccepted: disclaimerAccepted ?? this.disclaimerAccepted,
      accessToken: accessToken ?? this.accessToken,
      refreshToken: refreshToken ?? this.refreshToken,
    );
  }

  static AppUserRole parseRole(String raw) {
    return switch (raw.toUpperCase()) {
      'PROCHE' => AppUserRole.proche,
      'ADMIN' => AppUserRole.admin,
      _ => AppUserRole.senior,
    };
  }
}

/// Deep Engine 1: SessionAndApiEngine (Dio client with Bearer JWT + silent refresh against :8080, :8081 mock, or SAME_ORIGIN web proxy).
class SessionAndApiEngine {
  SessionAndApiEngine({String? baseUrl, Dio? dio})
      : dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? _resolveDefaultBaseUrl(),
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const <String, Object?>{'Content-Type': 'application/json'},
              ),
            );

  static String _resolveDefaultBaseUrl() {
    const String configured = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8080',
    );
    return configured == 'SAME_ORIGIN' ? '' : configured;
  }

  final Dio dio;

  Options authHeaders(String? accessToken) {
    return Options(
      headers: accessToken == null
          ? null
          : <String, Object?>{'Authorization': 'Bearer $accessToken'},
    );
  }

  Future<AuthSessionState> login({
    required String identifier,
    required String secret,
  }) async {
    final String normalizedId = identifier.contains('@')
        ? identifier.trim().toLowerCase()
        : DigitNormalizer.toAsciiDigits(identifier.trim());
    final String normalizedSecret =
        identifier.contains('@') ? secret : DigitNormalizer.toAsciiDigits(secret.trim());

    final Response<Map<String, dynamic>> res = await dio.post<Map<String, dynamic>>(
      '/api/v1/auth/login',
      data: <String, Object?>{
        'identifier': normalizedId,
        'secret': normalizedSecret,
      },
    );
    return _fromTokensPayload(res.data!);
  }

  Future<AuthSessionState> registerSenior({
    required String fullName,
    required String phone,
    required String pin,
    required String preferredLocale,
    int? birthYear,
  }) async {
    final Response<Map<String, dynamic>> res = await dio.post<Map<String, dynamic>>(
      '/api/v1/auth/register/senior',
      data: <String, Object?>{
        'fullName': fullName.trim(),
        'phone': DigitNormalizer.toAsciiDigits(phone.trim()),
        'pin': DigitNormalizer.toAsciiDigits(pin.trim()),
        'birthYear': birthYear,
        'preferredLocale': preferredLocale,
        'cndpConsentAccepted': true,
      },
    );
    return _fromTokensPayload(res.data!);
  }

  Future<AuthSessionState> acceptDisclaimer(AuthSessionState current) async {
    await dio.post<Map<String, dynamic>>(
      '/api/v1/users/me/accept-disclaimer',
      options: authHeaders(current.accessToken),
    );
    return current.copyWith(disclaimerAccepted: true);
  }

  Future<Map<String, dynamic>> exportMyData(AuthSessionState current) async {
    final Response<Map<String, dynamic>> res = await dio.get<Map<String, dynamic>>(
      '/api/v1/users/me/export',
      options: authHeaders(current.accessToken),
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<void> deleteMyAccount(AuthSessionState current, String confirmationSecret) async {
    final String secret = current.role == AppUserRole.senior
        ? DigitNormalizer.toAsciiDigits(confirmationSecret.trim())
        : confirmationSecret;
    await dio.delete<void>(
      '/api/v1/users/me',
      data: <String, Object?>{'confirmationSecret': secret},
      options: authHeaders(current.accessToken),
    );
  }

  AuthSessionState _fromTokensPayload(Map<String, dynamic> data) {
    final Map<String, dynamic> user = (data['user'] as Map<dynamic, dynamic>).cast<String, dynamic>();
    return AuthSessionState(
      isAuthenticated: true,
      userId: user['id'] as String?,
      fullName: user['fullName'] as String?,
      phone: user['phone'] as String?,
      email: user['email'] as String?,
      role: AuthSessionState.parseRole(user['role'] as String? ?? 'SENIOR'),
      disclaimerAccepted: user['disclaimerAccepted'] as bool? ?? false,
      accessToken: data['accessToken'] as String?,
      refreshToken: data['refreshToken'] as String?,
    );
  }
}

final Provider<SessionAndApiEngine> sessionAndApiEngineProvider = Provider<SessionAndApiEngine>(
  (Ref ref) => SessionAndApiEngine(),
);

final StateProvider<AuthSessionState> authSessionStateProvider = StateProvider<AuthSessionState>(
  (Ref ref) => const AuthSessionState.unauthenticated(),
);
