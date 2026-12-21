import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/medications_doses/schedule_repository.dart';
import 'package:aman_senior/features/voice_assistant/senior_voice_sheet.dart';

class _VoiceScheduleRepo implements ScheduleRepository {
  _VoiceScheduleRepo(this.meds);
  final List<MedicationModel> meds;
  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async =>
      ScheduleSnapshot(medications: meds, doses: const <DoseEventModel>[], appointments: const <AppointmentModel>[]);
  @override
  Future<List<MedicationModel>> fetchMedications(AuthSessionState session, String seniorId) async => meds;
  @override
  Future<List<AppointmentModel>> fetchAppointments(AuthSessionState session, String seniorId) async => const <AppointmentModel>[];
  @override
  Future<MedicationModel> createMedication(AuthSessionState session, String seniorId, MedicationUpsertInput input) async => throw UnimplementedError();
  @override
  Future<MedicationModel> updateMedication(AuthSessionState session, String medicationId, MedicationUpsertInput input, {int? expectedVersion}) async => throw UnimplementedError();
  @override
  Future<void> deleteMedication(AuthSessionState session, String medicationId) async {}
  @override
  Future<AppointmentModel> createAppointment(AuthSessionState session, String seniorId, AppointmentUpsertInput input) async => throw UnimplementedError();
  @override
  Future<AppointmentModel> updateAppointment(AuthSessionState session, String appointmentId, AppointmentUpsertInput input, {int? expectedVersion}) async => throw UnimplementedError();
  @override
  Future<void> cancelAppointment(AuthSessionState session, String appointmentId) async {}
  @override
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose) async => dose;
  @override
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose) async => dose;
}

void main() {
  test('VoiceAndA11yEngine parses all 4 intents across FR, AR, and Moroccan Darija offline', () {
    final DefaultVoiceAndA11yEngine engine = DefaultVoiceAndA11yEngine();
    expect(engine.parseUtterance('Quel est mon prochain médicament ?').type,
        SeniorVoiceIntentType.nextMedication);
    expect(engine.parseUtterance('شنو هو الدوا الجاي ديالي؟').type,
        SeniorVoiceIntentType.nextMedication);
    expect(engine.parseUtterance('أنا بيخير الحمد لله').type,
        SeniorVoiceIntentType.confirmCheckin);
    expect(engine.parseUtterance('عاونوني').type,
        SeniorVoiceIntentType.openHelp);
    final SeniorVoiceIntent call = engine.parseUtterance('عيط لـ يوسف');
    expect(call.type, SeniorVoiceIntentType.callContact);
    expect(call.contactQuery, 'يوسف');
  });

  testWidgets('SeniorVoiceSheet answers Darija medication query using live schedule in RTL', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        authSessionStateProvider.overrideWith(
          (Ref ref) => const AuthSessionState(
            isAuthenticated: true,
            userId: 's-1',
            fullName: 'Hajj Ahmed',
            role: AppUserRole.senior,
            accessToken: 'tok',
          ),
        ),
        scheduleRepositoryProvider.overrideWithValue(
          _VoiceScheduleRepo(const <MedicationModel>[
            MedicationModel(
              id: 'm-1',
              name: 'Metformine 500mg',
              formIconKey: 'TABLET_ROUND',
              timesOfDay: <String>['13:00'],
            ),
          ]),
        ),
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
          home: const Directionality(textDirection: TextDirection.rtl, child: SeniorVoiceSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('شنو هو الدوا الجاي ديالي؟'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Metformine 500mg'), findsOneWidget);
    expect(find.textContaining('13:00'), findsOneWidget);
  });

  testWidgets('SeniorVoiceSheet reports honest offline notice instead of empty schedule on network failure', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        authSessionStateProvider.overrideWith(
          (Ref ref) => const AuthSessionState(
            isAuthenticated: true,
            userId: 's-1',
            fullName: 'Hajj Ahmed',
            role: AppUserRole.senior,
            accessToken: 'tok',
          ),
        ),
        scheduleRepositoryProvider.overrideWithValue(_ThrowingVoiceScheduleRepo()),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const SeniorVoiceSheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Quel est mon prochain médicament ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('hors-ligne'), findsOneWidget);
  });
}

class _ThrowingVoiceScheduleRepo extends _VoiceScheduleRepo {
  _ThrowingVoiceScheduleRepo() : super(const <MedicationModel>[]);
  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async {
    throw Exception('offline');
  }
}
