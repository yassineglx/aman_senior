import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/assistance_sos/assistance_bar_slot.dart';
import 'package:aman_senior/features/assistance_sos/quick_contacts_slot.dart';
import 'package:aman_senior/features/daily_checkin/one_tap_checkin_hero_card.dart';
import 'package:aman_senior/features/medications_doses/next_medication_slot.dart';
import 'package:aman_senior/main.dart';
import 'package:aman_senior/shells/senior_home_slots.dart';

class _OfflineSafeStubInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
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
              'dosageNote': '5 mg — Après le repas',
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
    if (options.path.endsWith('/contacts')) {
      handler.resolve(
        Response<List<dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <Map<String, dynamic>>[
            <String, dynamic>{
              'caregiverId': 'cg-1',
              'fullName': 'Youssef Bennani',
              'relationshipLabel': 'Fils',
              'phone': '+212600000011',
              'whatsappUrl': 'https://wa.me/212600000011',
              'escalationRank': 1,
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
    'Senior Home passes 1.0x and 2.0x (200%) text scale across Light/Dark/HighContrast and FR/AR/Darija RTL without overflow',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final SemanticsHandle semantics = tester.ensureSemantics();
      try {

      final Dio dio = Dio()..interceptors.add(_OfflineSafeStubInterceptor());
      final SessionAndApiEngine api = SessionAndApiEngine(dio: dio);

      final ProviderContainer container = ProviderContainer(
        overrides: <Override>[
          sessionAndApiEngineProvider.overrideWithValue(api),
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

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const AmanSeniorApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify >= 48x48 dp tap targets & >= 64dp hero button on Senior Home at standard scale
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      final Finder heroCheckin = find.byKey(const Key('one_tap_checkin_button'));
      expect(tester.getSize(heroCheckin).height, greaterThanOrEqualTo(64));

      const List<Locale> locales = <Locale>[
        Locale('fr'),
        Locale('ar'),
        Locale('ar', 'MA'),
      ];
      const List<AmanThemeVariant> themes = AmanThemeVariant.values;
      const List<double> scales = <double>[1.0, 2.0];

      for (final Locale locale in locales) {
        for (final AmanThemeVariant theme in themes) {
          for (final double scale in scales) {
            container.read(a11yPreferencesProvider.notifier)
              ..setLocale(locale)
              ..setTheme(theme)
              ..setFontScale(scale);
            await tester.pumpAndSettle();

            // Zero layout overflow exceptions permitted
            expect(tester.takeException(), isNull);

            final BuildContext ctx = tester.element(find.byType(Scaffold));
            final TextDirection expectedDir =
                locale.languageCode == 'ar' ? TextDirection.rtl : TextDirection.ltr;
            expect(Directionality.of(ctx), expectedDir);
          }
        }
      }
      } finally {
        semantics.dispose();
      }
    },
  );
}
