import 'package:aman_senior/core/storage_sync/sync_and_storage_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('enqueues offline mutations idempotently in FIFO order and removes on dispatch', () async {
    final InMemoryOutboxSyncEngine engine = InMemoryOutboxSyncEngine();
    final DateTime t0 = DateTime.utc(2026, 12, 19, 8, 0);

    await engine.enqueueMutation(
      OutboxMutation(
        idempotencyKey: 'dose-1',
        endpoint: '/api/v1/doses/taken',
        method: 'POST',
        payload: const <String, Object?>{'medicationId': 'm1'},
        clientTimestampUtc: t0,
      ),
    );
    await engine.enqueueMutation(
      OutboxMutation(
        idempotencyKey: 'dose-1',
        endpoint: '/api/v1/doses/taken',
        method: 'POST',
        payload: const <String, Object?>{'medicationId': 'm1'},
        clientTimestampUtc: t0,
      ),
    );
    await engine.enqueueMutation(
      OutboxMutation(
        idempotencyKey: 'checkin-1',
        endpoint: '/api/v1/seniors/s1/checkins',
        method: 'POST',
        payload: const <String, Object?>{'source': 'BUTTON'},
        clientTimestampUtc: t0.add(const Duration(minutes: 5)),
      ),
    );

    final List<OutboxMutation> pending = await engine.peekPendingMutations();
    expect(pending.length, equals(2));
    expect(pending.first.idempotencyKey, equals('dose-1'));
    expect(pending.last.idempotencyKey, equals('checkin-1'));

    await engine.markDispatched('dose-1');
    final List<OutboxMutation> remaining = await engine.peekPendingMutations();
    expect(remaining.length, equals(1));
    expect(remaining.single.idempotencyKey, equals('checkin-1'));
  });
}
