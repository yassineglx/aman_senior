import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class OutboxMutation {
  const OutboxMutation({
    required this.idempotencyKey,
    required this.endpoint,
    required this.method,
    required this.payload,
    required this.clientTimestampUtc,
  });

  final String idempotencyKey;
  final String endpoint;
  final String method;
  final Map<String, Object?> payload;
  final DateTime clientTimestampUtc;

  Map<String, Object?> toJson() => <String, Object?>{
        'idempotencyKey': idempotencyKey,
        'endpoint': endpoint,
        'method': method,
        'payload': payload,
        'clientTimestampUtc': clientTimestampUtc.toIso8601String(),
      };

  static OutboxMutation fromJson(Map<String, dynamic> json) => OutboxMutation(
        idempotencyKey: json['idempotencyKey'] as String,
        endpoint: json['endpoint'] as String,
        method: json['method'] as String? ?? 'POST',
        payload: (json['payload'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, Object?>(),
        clientTimestampUtc: DateTime.parse(json['clientTimestampUtc'] as String).toUtc(),
      );
}

/// Deep Engine 2: SyncAndStorageEngine
/// FIFO offline mutation outbox persisted via FlutterSecureStorage (Android, iOS & Web)
/// with automatic idempotent replay on reconnect.
abstract interface class SyncAndStorageEngine {
  Future<void> enqueueMutation(OutboxMutation mutation);
  Future<List<OutboxMutation>> peekPendingMutations();
  Future<void> markDispatched(String idempotencyKey);
  Future<int> flushPendingMutations(Dio dio, String? accessToken);
}

class InMemoryOutboxSyncEngine implements SyncAndStorageEngine {
  final List<OutboxMutation> _queue = <OutboxMutation>[];

  @override
  Future<void> enqueueMutation(OutboxMutation mutation) async {
    final bool exists = _queue.any((OutboxMutation m) => m.idempotencyKey == mutation.idempotencyKey);
    if (!exists) {
      _queue.add(mutation);
    }
  }

  @override
  Future<List<OutboxMutation>> peekPendingMutations() async {
    return List<OutboxMutation>.unmodifiable(_queue);
  }

  @override
  Future<void> markDispatched(String idempotencyKey) async {
    _queue.removeWhere((OutboxMutation m) => m.idempotencyKey == idempotencyKey);
  }

  @override
  Future<int> flushPendingMutations(Dio dio, String? accessToken) async {
    return _replayFifo(this, dio, accessToken);
  }
}

class PersistentOutboxSyncEngine implements SyncAndStorageEngine {
  PersistentOutboxSyncEngine({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const String _outboxKey = 'aman_senior_offline_outbox_v1';
  final FlutterSecureStorage _storage;
  final List<OutboxMutation> _memory = <OutboxMutation>[];
  bool _loaded = false;

  Future<void> _ensureLoaded() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final String? raw = await _storage.read(key: _outboxKey);
      if (raw != null && raw.isNotEmpty) {
        final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
        _memory
          ..clear()
          ..addAll(
            decoded
                .whereType<Map<dynamic, dynamic>>()
                .map((Map<dynamic, dynamic> m) => OutboxMutation.fromJson(m.cast<String, dynamic>())),
          );
      }
    } catch (_) {
      // Safe fallback to in-memory list when storage plugin unavailable (e.g., widget tests).
    }
  }

  Future<void> _save() async {
    try {
      await _storage.write(
        key: _outboxKey,
        value: jsonEncode(_memory.map((OutboxMutation m) => m.toJson()).toList()),
      );
    } catch (_) {
      // Safe fallback.
    }
  }

  @override
  Future<void> enqueueMutation(OutboxMutation mutation) async {
    await _ensureLoaded();
    if (!_memory.any((OutboxMutation m) => m.idempotencyKey == mutation.idempotencyKey)) {
      _memory.add(mutation);
      await _save();
    }
  }

  @override
  Future<List<OutboxMutation>> peekPendingMutations() async {
    await _ensureLoaded();
    return List<OutboxMutation>.unmodifiable(_memory);
  }

  @override
  Future<void> markDispatched(String idempotencyKey) async {
    await _ensureLoaded();
    _memory.removeWhere((OutboxMutation m) => m.idempotencyKey == idempotencyKey);
    await _save();
  }

  @override
  Future<int> flushPendingMutations(Dio dio, String? accessToken) async {
    await _ensureLoaded();
    return _replayFifo(this, dio, accessToken);
  }
}

Future<int> _replayFifo(SyncAndStorageEngine engine, Dio dio, String? accessToken) async {
  if (accessToken == null || accessToken.isEmpty) return 0;
  final List<OutboxMutation> snapshot = await engine.peekPendingMutations();
  int flushed = 0;
  for (final OutboxMutation m in snapshot) {
    try {
      await dio.request<dynamic>(
        m.endpoint,
        data: m.payload,
        options: Options(
          method: m.method,
          headers: <String, Object?>{
            'Authorization': 'Bearer $accessToken',
            'X-Idempotency-Key': m.idempotencyKey,
          },
        ),
      );
      await engine.markDispatched(m.idempotencyKey);
      flushed += 1;
    } on DioException catch (e) {
      final int? status = e.response?.statusCode;
      // Drop permanently rejected client errors (except 401/429) so queue never stalls forever.
      if (status != null && status >= 400 && status < 500 && status != 401 && status != 429) {
        await engine.markDispatched(m.idempotencyKey);
      } else {
        break; // Still offline or auth expired: keep FIFO order intact.
      }
    } catch (_) {
      break;
    }
  }
  return flushed;
}

final Provider<SyncAndStorageEngine> syncAndStorageEngineProvider = Provider<SyncAndStorageEngine>(
  (Ref ref) => PersistentOutboxSyncEngine(),
);
