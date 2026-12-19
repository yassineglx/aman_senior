import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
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

  Map<String, Object?> toJson() => <String, Object?>{
        'isAuthenticated': isAuthenticated,
        'userId': userId,
        'fullName': fullName,
        'phone': phone,
        'email': email,
        'role': role?.name.toUpperCase(),
        'disclaimerAccepted': disclaimerAccepted,
        'accessToken': accessToken,
        'refreshToken': refreshToken,
      };

  static AuthSessionState fromJson(Map<String, dynamic> json) {
    final bool authed = json['isAuthenticated'] as bool? ?? false;
    if (!authed) return const AuthSessionState.unauthenticated();
    return AuthSessionState(
      isAuthenticated: true,
      userId: json['userId'] as String?,
      fullName: json['fullName'] as String?,
      phone: json['phone'] as String?,
      email: json['email'] as String?,
      role: parseRole(json['role'] as String? ?? 'SENIOR'),
      disclaimerAccepted: json['disclaimerAccepted'] as bool? ?? false,
      accessToken: json['accessToken'] as String?,
      refreshToken: json['refreshToken'] as String?,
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

/// Deep Engine 1: SessionAndApiEngine
/// - Supports :8080, :8081 mock, or SAME_ORIGIN reverse proxy on Web.
/// - Persists JWT session securely via FlutterSecureStorage (gracefully falls back in tests).
/// - Silently rotates expired 15m access tokens via /api/v1/auth/refresh on HTTP 401.
class SessionAndApiEngine {
  SessionAndApiEngine({
    String? baseUrl,
    Dio? dio,
    FlutterSecureStorage? secureStorage,
    this.onSessionRefreshed,
    this.onSessionExpired,
  })  : _storage = secureStorage ?? const FlutterSecureStorage(),
        dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: baseUrl ?? _resolveDefaultBaseUrl(),
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
                headers: const <String, Object?>{'Content-Type': 'application/json'},
              ),
            ) {
    _installRefreshInterceptor();
  }

  static const String _storageKey = 'aman_senior_auth_session_v1';

  final FlutterSecureStorage _storage;
  final Dio dio;
  final void Function(AuthSessionState updated)? onSessionRefreshed;
  final void Function()? onSessionExpired;
  AuthSessionState? _cachedSession;
  bool _isRefreshing = false;

  static String _resolveDefaultBaseUrl() {
    const String configured = String.fromEnvironment(
      'API_BASE_URL',
      defaultValue: 'http://localhost:8080',
    );
    return configured == 'SAME_ORIGIN' ? '' : configured;
  }

  void _installRefreshInterceptor() {
    dio.interceptors.add(
      QueuedInterceptorsWrapper(
        onError: (DioException err, ErrorInterceptorHandler handler) async {
          final int? status = err.response?.statusCode;
          final String path = err.requestOptions.path;
          final bool alreadyRetried = err.requestOptions.extra['__aman_retried'] == true;
          final AuthSessionState? current = _cachedSession;

          if (status != 401 ||
              alreadyRetried ||
              _isRefreshing ||
              path.contains('/auth/login') ||
              path.contains('/auth/refresh') ||
              current?.refreshToken == null) {
            handler.next(err);
            return;
          }

          _isRefreshing = true;
          try {
            final Dio refreshClient = Dio(
              BaseOptions(
                baseUrl: dio.options.baseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 10),
                headers: const <String, Object?>{'Content-Type': 'application/json'},
              ),
            );
            final Response<Map<String, dynamic>> res = await refreshClient.post<Map<String, dynamic>>(
              '/api/v1/auth/refresh',
              data: <String, Object?>{'refreshToken': current!.refreshToken},
            );
            final AuthSessionState updated = _fromTokensPayload(res.data!);
            await persistSession(updated);
            onSessionRefreshed?.call(updated);

            err.requestOptions.extra['__aman_retried'] = true;
            err.requestOptions.headers['Authorization'] = 'Bearer ${updated.accessToken}';
            final Response<dynamic> retried = await dio.fetch<dynamic>(err.requestOptions);
            handler.resolve(retried);
          } catch (_) {
            await clearSession();
            onSessionExpired?.call();
            handler.next(err);
          } finally {
            _isRefreshing = false;
          }
        },
      ),
    );
  }

  Options authHeaders(String? accessToken) {
    return Options(
      headers: accessToken == null
          ? null
          : <String, Object?>{'Authorization': 'Bearer $accessToken'},
    );
  }

  Future<void> persistSession(AuthSessionState session) async {
    _cachedSession = session;
    try {
      await _storage.write(key: _storageKey, value: jsonEncode(session.toJson()));
    } catch (_) {
      // Safe fallback in headless tests or restricted environments.
    }
  }

  Future<AuthSessionState?> restoreSession() async {
    try {
      final String? raw = await _storage.read(key: _storageKey);
      if (raw == null || raw.isEmpty) return null;
      final AuthSessionState restored = AuthSessionState.fromJson(
        (jsonDecode(raw) as Map<dynamic, dynamic>).cast<String, dynamic>(),
      );
      _cachedSession = restored.isAuthenticated ? restored : null;
      return _cachedSession;
    } catch (_) {
      return null;
    }
  }

  Future<void> clearSession() async {
    _cachedSession = null;
    try {
      await _storage.delete(key: _storageKey);
    } catch (_) {
      // Safe fallback.
    }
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
    final AuthSessionState session = _fromTokensPayload(res.data!);
    await persistSession(session);
    return session;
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
    final AuthSessionState session = _fromTokensPayload(res.data!);
    await persistSession(session);
    return session;
  }

  Future<void> logout(AuthSessionState current) async {
    try {
      await dio.post<void>(
        '/api/v1/auth/logout',
        data: <String, Object?>{'refreshToken': current.refreshToken},
        options: authHeaders(current.accessToken),
      );
    } catch (_) {
      // Always clear local session even if offline.
    }
    await clearSession();
  }

  Future<AuthSessionState> acceptDisclaimer(AuthSessionState current) async {
    await dio.post<Map<String, dynamic>>(
      '/api/v1/users/me/accept-disclaimer',
      options: authHeaders(current.accessToken),
    );
    final AuthSessionState updated = current.copyWith(disclaimerAccepted: true);
    await persistSession(updated);
    return updated;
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
    await clearSession();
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

final StateProvider<AuthSessionState> authSessionStateProvider = StateProvider<AuthSessionState>(
  (Ref ref) => const AuthSessionState.unauthenticated(),
);

final Provider<SessionAndApiEngine> sessionAndApiEngineProvider = Provider<SessionAndApiEngine>(
  (Ref ref) => SessionAndApiEngine(
    onSessionRefreshed: (AuthSessionState updated) {
      ref.read(authSessionStateProvider.notifier).state = updated;
    },
    onSessionExpired: () {
      ref.read(authSessionStateProvider.notifier).state =
          const AuthSessionState.unauthenticated();
    },
  ),
);
