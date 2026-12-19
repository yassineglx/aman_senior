import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/storage_sync/sync_and_storage_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/daily_checkin/checkin_repository.dart';
import 'package:aman_senior/features/daily_checkin/one_tap_checkin_hero_card.dart';

class _FakeCheckinRepository extends CheckinRepository {
  _FakeCheckinRepository()
      : super(SessionAndApiEngine(), InMemoryOutboxSyncEngine());

  int confirmCalls = 0;
  int undoCalls = 0;

  @override
  Future<List<DailyCheckinModel>> fetchHistory(
    AuthSessionState session,
    String seniorId,
  ) async {
    return <DailyCheckinModel>[];
  }

  @override
  Future<DailyCheckinModel> confirmToday(
    AuthSessionState session,
    String seniorId, {
    String? mood,
    String source = 'BUTTON',
  }) async {
    confirmCalls += 1;
    return DailyCheckinModel(
      id: 'chk-1',
      seniorId: seniorId,
      localDate: '2026-12-19',
      confirmedAtUtc: DateTime.utc(2026, 12, 19, 8, 15),
      mood: mood,
      undoAllowedSeconds: 60,
    );
  }

  @override
  Future<bool> undoToday(AuthSessionState session, String seniorId) async {
    undoCalls += 1;
    return true;
  }
}

void main() {
  testWidgets(
    '1-tap check-in confirms immediately with ZERO modal and exposes >= 56dp 10s Undo pill',
    (WidgetTester tester) async {
      final _FakeCheckinRepository fakeRepo = _FakeCheckinRepository();
      const AuthSessionState seniorSession = AuthSessionState(
        isAuthenticated: true,
        userId: 'senior-1',
        fullName: 'Hajj Ahmed',
        role: AppUserRole.senior,
        disclaimerAccepted: true,
        accessToken: 'jwt-test',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authSessionStateProvider.overrideWith((Ref ref) => seniorSession),
            checkinRepositoryProvider.overrideWithValue(fakeRepo),
          ],
          child: MaterialApp(
            theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
            home: const Scaffold(
              body: Padding(
                padding: EdgeInsets.all(16),
                child: OneTapCheckinHeroCard(),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1 single tap confirms immediately without any dialog.
      await tester.tap(find.byKey(const Key('one_tap_checkin_button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(AlertDialog), findsNothing);
      expect(fakeRepo.confirmCalls, 1);
      expect(find.text("C'est confirmé — Merci !"), findsOneWidget);

      final Finder undoPill = find.byKey(const Key('checkin_undo_pill'));
      expect(undoPill, findsOneWidget);
      expect(find.textContaining('Annuler (10s)'), findsOneWidget);
      expect(tester.getSize(undoPill).height, greaterThanOrEqualTo(56));

      // Tapping Undo restores the unconfirmed button.
      await tester.tap(undoPill);
      await tester.pumpAndSettle();
      expect(fakeRepo.undoCalls, 1);
      expect(find.byKey(const Key('one_tap_checkin_button')), findsOneWidget);
      expect(find.text('Confirmation annulée'), findsOneWidget);
    },
  );
}
