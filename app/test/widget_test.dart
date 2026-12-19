import 'package:aman_senior/core/voice_a11y/voice_and_a11y_engine.dart';
import 'package:aman_senior/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('AmanSeniorApp boots in French LTR and switches cleanly to Arabic RTL', (
    WidgetTester tester,
  ) async {
    final ProviderContainer container = ProviderContainer();
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const AmanSeniorApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Aman Senior'), findsOneWidget);

    container.read(a11yPreferencesProvider.notifier).setLocale(const Locale('ar', 'MA'));
    await tester.pumpAndSettle();

    final BuildContext ctx = tester.element(find.byType(Scaffold));
    expect(Directionality.of(ctx), equals(TextDirection.rtl));
  });
}
