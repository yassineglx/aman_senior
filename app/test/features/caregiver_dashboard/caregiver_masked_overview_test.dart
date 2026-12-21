import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_overview_screen.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_repository.dart';
import 'package:aman_senior/shells/caregiver_shell.dart';

class _FakeCaregiverRepository extends CaregiverRepository {
  _FakeCaregiverRepository() : super(SessionAndApiEngine());

  String? ackedAlertId;

  @override
  Future<List<LinkedSeniorSummary>> listLinkedSeniors(AuthSessionState session) async {
    return const <LinkedSeniorSummary>[
      LinkedSeniorSummary(seniorId: 's-1', seniorName: 'Hajj Ahmed Bennani'),
    ];
  }

  @override
  Future<CaregiverSeniorOverview> fetchOverview(
    AuthSessionState session,
    String seniorId,
  ) async {
    return const CaregiverSeniorOverview(
      seniorId: 's-1',
      seniorName: 'Hajj Ahmed Bennani',
      grantedPermissions: CarePermissionsView(
        canViewCheckins: true,
        canViewMedications: false,
        canViewAppointments: false,
        canEditReminders: false,
        receivesAbsenceAlerts: true,
        receivesMissedDoseAlerts: false,
        receivesHelpRequests: true,
      ),
      todayCheckin: <String, dynamic>{'confirmed': true, 'mood': 'GOOD'},
      openAlerts: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'alert-1',
          'alertType': 'ABSENCE',
          'title': 'Absence détectée',
          'body': 'Aucune confirmation à 11:30',
        },
      ],
    );
  }

  @override
  Future<void> acknowledgeAlert(AuthSessionState session, String alertId) async {
    ackedAlertId = alertId;
  }
}

void main() {
  testWidgets(
    'Caregiver with masked medications sees privacy card (no leaks) and can acknowledge absence alert',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final _FakeCaregiverRepository fake = _FakeCaregiverRepository();
      const AuthSessionState khadija = AuthSessionState(
        isAuthenticated: true,
        userId: 'cg-khadija',
        fullName: 'Khadija Bennani',
        role: AppUserRole.proche,
        disclaimerAccepted: true,
        accessToken: 'jwt',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authSessionStateProvider.overrideWith((Ref ref) => khadija),
            caregiverRepositoryProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
            home: const Scaffold(body: CaregiverOverviewScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("Non partagé — respect de l'espace personnel"), findsNWidgets(2));
      expect(find.textContaining('Simvastatine'), findsNothing);

      await tester.tap(find.text("Je l'appelle"));
      await tester.pumpAndSettle();
      expect(fake.ackedAlertId, 'alert-1');
    },
  );

  testWidgets('CaregiverShell & CaregiverOverviewScreen render Arabic RTL labels in ar_MA locale', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 1100);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final _FakeCaregiverRepository fake = _FakeCaregiverRepository();
    const AuthSessionState khadija = AuthSessionState(
      isAuthenticated: true,
      userId: 'cg-khadija',
      fullName: 'Khadija Bennani',
      role: AppUserRole.proche,
      disclaimerAccepted: true,
      accessToken: 'jwt',
    );
    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        authSessionStateProvider.overrideWith((Ref ref) => khadija),
        caregiverRepositoryProvider.overrideWithValue(fake),
      ],
    );
    addTearDown(container.dispose);
    container.read(a11yPreferencesProvider.notifier).setLocale(const Locale('ar', 'MA'));

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          locale: const Locale('ar', 'MA'),
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('ar', 'MA')),
          home: const Directionality(textDirection: TextDirection.rtl, child: CaregiverShell()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('أقاربي'), findsOneWidget);
    expect(find.text('التنبيهات'), findsOneWidget);
    expect(find.text('حسابي'), findsOneWidget);
    expect(find.text('غير مشارك — احترام الخصوصية'), findsNWidgets(2));
    expect(find.text('سأتصل به'), findsOneWidget);
  });
}
