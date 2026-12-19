import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/storage_sync/sync_and_storage_engine.dart';

class DailyCheckinModel {
  const DailyCheckinModel({
    required this.id,
    required this.seniorId,
    required this.localDate,
    required this.confirmedAtUtc,
    this.mood,
    this.source = 'BUTTON',
    this.undoAllowedSeconds = 60,
    this.pendingSync = false,
  });

  final String id;
  final String seniorId;
  final String localDate;
  final DateTime confirmedAtUtc;
  final String? mood;
  final String source;
  final int undoAllowedSeconds;
  final bool pendingSync;

  factory DailyCheckinModel.fromJson(Map<String, dynamic> json) {
    return DailyCheckinModel(
      id: json['id'] as String? ?? 'local-checkin',
      seniorId: json['seniorId'] as String? ?? '',
      localDate: json['localDate'] as String? ?? _todayIso(),
      confirmedAtUtc: json['confirmedAtUtc'] != null
          ? DateTime.parse(json['confirmedAtUtc'] as String).toUtc()
          : DateTime.now().toUtc(),
      mood: json['mood'] as String?,
      source: json['source'] as String? ?? 'BUTTON',
      undoAllowedSeconds: (json['undoAllowedSeconds'] as num?)?.toInt() ?? 60,
    );
  }

  DailyCheckinModel copyWith({String? mood, int? undoAllowedSeconds, bool? pendingSync}) {
    return DailyCheckinModel(
      id: id,
      seniorId: seniorId,
      localDate: localDate,
      confirmedAtUtc: confirmedAtUtc,
      mood: mood ?? this.mood,
      source: source,
      undoAllowedSeconds: undoAllowedSeconds ?? this.undoAllowedSeconds,
      pendingSync: pendingSync ?? this.pendingSync,
    );
  }

  static String _todayIso() {
    final DateTime now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}

class CheckinRepository {
  CheckinRepository(this._api, this._outbox);

  final SessionAndApiEngine _api;
  final SyncAndStorageEngine _outbox;

  String _todayKey(String seniorId) => 'checkin-$seniorId-${DailyCheckinModel._todayIso()}';

  Future<List<DailyCheckinModel>> fetchHistory(
    AuthSessionState session,
    String seniorId,
  ) async {
    final Response<dynamic> res = await _api.dio.get<dynamic>(
      '/api/v1/seniors/$seniorId/checkins',
      options: _api.authHeaders(session.accessToken),
    );
    final List<dynamic> list = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> raw) => DailyCheckinModel.fromJson(raw.cast<String, dynamic>()))
        .toList();
  }

  Future<DailyCheckinModel> confirmToday(
    AuthSessionState session,
    String seniorId, {
    String? mood,
    String source = 'BUTTON',
  }) async {
    final DateTime nowUtc = DateTime.now().toUtc();
    final String localDate = DailyCheckinModel._todayIso();
    final Map<String, Object?> payload = <String, Object?>{
      'localDate': localDate,
      'confirmedAtUtc': nowUtc.toIso8601String(),
      if (mood != null) 'mood': mood,
      'source': source,
    };
    try {
      final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/seniors/$seniorId/checkins',
        data: payload,
        options: _api.authHeaders(session.accessToken),
      );
      if (res.data != null) {
        return DailyCheckinModel.fromJson(res.data!);
      }
    } catch (_) {
      await _outbox.enqueueMutation(
        OutboxMutation(
          idempotencyKey: _todayKey(seniorId),
          endpoint: '/api/v1/seniors/$seniorId/checkins',
          method: 'POST',
          payload: payload,
          clientTimestampUtc: nowUtc,
        ),
      );
    }
    return DailyCheckinModel(
      id: _todayKey(seniorId),
      seniorId: seniorId,
      localDate: localDate,
      confirmedAtUtc: nowUtc,
      mood: mood,
      source: source,
      undoAllowedSeconds: 60,
      pendingSync: true,
    );
  }

  Future<bool> undoToday(AuthSessionState session, String seniorId) async {
    final String pendingKey = _todayKey(seniorId);
    final List<OutboxMutation> pending = await _outbox.peekPendingMutations();
    if (pending.any((OutboxMutation m) => m.idempotencyKey == pendingKey)) {
      await _outbox.markDispatched(pendingKey);
      return true;
    }
    try {
      await _api.dio.delete<void>(
        '/api/v1/seniors/$seniorId/checkins/today',
        options: _api.authHeaders(session.accessToken),
      );
      return true;
    } on DioException catch (e) {
      if (e.response?.statusCode == 409) {
        return false;
      }
      // If offline/unreachable during immediate UI undo, allow local revert UX safely.
      return true;
    }
  }
}

final Provider<CheckinRepository> checkinRepositoryProvider = Provider<CheckinRepository>(
  (Ref ref) => CheckinRepository(
    ref.watch(sessionAndApiEngineProvider),
    ref.watch(syncAndStorageEngineProvider),
  ),
);

/// Shared reactive state for today's check-in across Home Slot & Calendar Screen.
final StateProvider<DailyCheckinModel?> todayCheckinStateProvider = StateProvider<DailyCheckinModel?>(
  (Ref ref) => null,
);
