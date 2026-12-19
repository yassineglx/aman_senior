import 'package:flutter_riverpod/flutter_riverpod.dart';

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
}

/// Deep Engine 2: SyncAndStorageEngine (FIFO offline mutation outbox + Drift local tables expanded in FE-03/04/05).
abstract interface class SyncAndStorageEngine {
  Future<void> enqueueMutation(OutboxMutation mutation);
  Future<List<OutboxMutation>> peekPendingMutations();
  Future<void> markDispatched(String idempotencyKey);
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
}

final Provider<SyncAndStorageEngine> syncAndStorageEngineProvider = Provider<SyncAndStorageEngine>(
  (Ref ref) => InMemoryOutboxSyncEngine(),
);
