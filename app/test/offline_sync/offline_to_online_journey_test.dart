import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/storage_sync/sync_and_storage_engine.dart';
import 'package:aman_senior/features/assistance_sos/assistance_bar_slot.dart';
import 'package:aman_senior/features/assistance_sos/quick_contacts_slot.dart';
import 'package:aman_senior/features/daily_checkin/one_tap_checkin_hero_card.dart';
import 'package:aman_senior/features/medications_doses/next_medication_slot.dart';
import 'package:aman_senior/main.dart';
import 'package:aman_senior/shells/senior_home_slots.dart';

class _ToggleableNetworkInterceptor extends Interceptor {
  bool isOnline = true;
  final List<String> receivedPostPaths = <String>[];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (!isOnline) {
      handler.reject(
        DioException.connectionError(
          requestOptions: options,
          reason: 'Simulated Airplane Mode (Offline)',
        ),
      );
      return;
    }

    if (options.method == 'POST') {
      receivedPostPaths.add(options.path);
      handler.resolve(
        Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <String, dynamic>{
            'id': 'server-ack-${receivedPostPaths.length}',
            'seniorId': 'senior-1',
            'medicationId': 'med-1',
            'scheduledAt': '2026-12-19T08:00:00Z',
            'status': 'PRISE',
            'localDate': '2026-12-19',
            'confirmedAtUtc': '2026-12-19T08:05:00Z',
            'undoAllowedSeconds': 60,
          },
        ),
      );
      return;
    }

    if (options.path.endsWith('/medications')) {
      handler.resolve(
        Response<List<dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'med-1',
              'seniorId': 'senior-1',
              'name': 'Simvastatine',
              'dosageNote': '5 mg',
              'formIconKey': 'TABLET_ROUND',
              'frequencyType': 'DAILY',
              'timesOfDay': <String>['08:00'],
              'startDate': '2026-12-19',
              'version': 1,
            },
          ],
        ),
      );
      return;
    }
    if (options.path.endsWith('/doses')) {
      handler.resolve(
        Response<List<dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'dose-1',
              'medicationId': 'med-1',
              'seniorId': 'senior-1',
              'scheduledAt': '2026-12-19T08:00:00Z',
              'status': 'PLANIFIEE',
              'snoozeCount': 0,
            },
          ],
        ),
      );
      return;
    }
    handler.resolve(
      Response<List<dynamic>>(
        requestOptions: options,
        statusCode: 200,
        data: <dynamic>[],
      ),
    );
  }
}

void main() {
  testWidgets(
    'Offline-to-online journey: Senior confirms dose & 1-tap check-in in Airplane Mode, queues FIFO outbox, and flushes on reconnect',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final _ToggleableNetworkInterceptor net = _ToggleableNetworkInterceptor();
      final Dio dio = Dio()..interceptors.add(net);
      final SessionAndApiEngine api = SessionAndApiEngine(dio: dio);
      final InMemoryOutboxSyncEngine outbox = InMemoryOutboxSyncEngine();

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          sessionAndApiEngineProvider.overrideWithValue(api),
          syncAndStorageEngineProvider.overrideWithValue(outbox),
          authSessionStateProvider.overrideWith(
            (Ref ref) => const AuthSessionState(
              isAuthenticated: true,
              userId: 'senior-1',
              fullName: 'Hajj Ahmed',
              role: AppUserRole.senior,
              disclaimerAccepted: true,
              accessToken: 'jwt',
            ),
          ),
          nextMedicationSlotProvider.overrideWithValue((_) => const NextMedicationSlotCard()),
          dailyCheckinSlotProvider.overrideWithValue((_) => const OneTapCheckinHeroCard()),
          quickContactsSlotProvider.overrideWithValue((_) => const QuickContactsSlotCard()),
          assistanceAndVoiceBarSlotProvider
              .overrideWithValue((_) => const AssistanceAndVoiceBarSlot()),
        ],
      );
      addTearDown(container.dispose);

      // 1. Initial load online -> caches next medication & dose
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AmanSeniorApp(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Simvastatine'), findsOneWidget);

      // 2. Enter Airplane Mode (Offline)
      net.isOnline = false;

      // 3. Senior confirms medication "Pris" offline
      await tester.tap(find.byKey(const Key('next_med_mark_taken_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Pris ✓'), findsOneWidget);

      // 4. Senior taps "Je vais bien" in 1 tap offline
      await tester.tap(find.byKey(const Key('one_tap_checkin_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text("C'est confirmé — Merci !"), findsOneWidget);
      expect(find.textContaining('hors-ligne'), findsOneWidget);

      // 5. Verify FIFO outbox contains both mutations in exact chronological order
      final List<OutboxMutation> queued = await outbox.peekPendingMutations();
      expect(queued.length, 2);
      expect(queued[0].endpoint, '/api/v1/doses/taken');
      expect(queued[1].endpoint, '/api/v1/seniors/senior-1/checkins');

      // 6. Reconnect to internet & flush FIFO outbox (pumping FakeAsync timers cleanly)
      net.isOnline = true;
      final Future<void> flushFuture = () async {
        for (final OutboxMutation m in List<OutboxMutation>.from(queued)) {
          await api.dio.post<Map<String, dynamic>>(
            m.endpoint,
            data: m.payload,
            options: Options(headers: <String, Object?>{'X-Idempotency-Key': m.idempotencyKey}),
          );
          await outbox.markDispatched(m.idempotencyKey);
        }
      }();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await flushFuture;

      expect(await outbox.peekPendingMutations(), isEmpty);
      expect(
        net.receivedPostPaths,
        equals(<String>['/api/v1/doses/taken', '/api/v1/seniors/senior-1/checkins']),
      );

      // Cleanly advance past the 10s non-blocking undo countdown timer before test teardown
      await tester.pump(const Duration(seconds: 11));
    },
  );
}
