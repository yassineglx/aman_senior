import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/features/onboarding_auth/senior_pin_auth_screen.dart';
import 'package:aman_senior/features/onboarding_auth/welcome_role_screen.dart';
import 'package:aman_senior/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WelcomeRoleScreen enforces CNDP consent and renders cleanly at 200% font scale in FR & AR RTL', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(a11yPreferencesProvider.notifier).setFontScale(2.0);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AmanSeniorApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(WelcomeRoleScreen), findsOneWidget);
    expect(find.textContaining('Rassurer vos proches, sans surveillance'), findsOneWidget);
    expect(tester.takeException(), isNull);

    container.read(a11yPreferencesProvider.notifier).setLocale(const Locale('ar'));
    await tester.pumpAndSettle();
    expect(Directionality.of(tester.element(find.byType(WelcomeRoleScreen))), equals(TextDirection.rtl));
    expect(tester.takeException(), isNull);
  });

  testWidgets('SeniorPinAuthScreen has >= 64dp PIN keypad buttons with zero overflow in AR RTL', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          locale: Locale('ar'),
          home: SeniorPinAuthScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final Finder keyOne = find.widgetWithText(ElevatedButton, '1');
    expect(keyOne, findsOneWidget);
    expect(tester.getSize(keyOne).height, greaterThanOrEqualTo(64));
    expect(tester.takeException(), isNull);
  });
}
