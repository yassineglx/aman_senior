import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/voice_assistant/senior_voice_sheet.dart';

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

  testWidgets('SeniorVoiceSheet answers Darija medication query offline in RTL', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ProviderContainer container = ProviderContainer(
      overrides: <Override>[
        authSessionStateProvider.overrideWith((Ref ref) => const AuthSessionState.unauthenticated()),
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
    expect(find.textContaining('Simvastatine'), findsOneWidget);
  });
}
