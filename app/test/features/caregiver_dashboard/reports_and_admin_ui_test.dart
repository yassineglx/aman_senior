import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/caregiver_dashboard/caregiver_adherence_report_screen.dart';
import 'package:aman_senior/shells/admin_shell.dart';

class _StubInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (options.path.contains('/stats')) {
      handler.resolve(
        Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <String, dynamic>{
            'seniorId': 's-1',
            'days': 7,
            'medicationAdherence': <String, dynamic>{
              'takenCount': 13,
              'missedCount': 1,
              'adherenceRatePercent': 98,
              'dailyBreakdown': <Map<String, dynamic>>[
                <String, dynamic>{'date': '2026-12-19', 'taken': 2},
              ],
            },
            'checkinRegularity': <String, dynamic>{
              'confirmedDays': 7,
              'totalActiveDays': 7,
              'regularityRatePercent': 100,
            },
          },
        ),
      );
      return;
    }
    if (options.path.contains('/admin/system-health')) {
      handler.resolve(
        Response<Map<String, dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <String, dynamic>{
            'status': 'UP',
            'transportMode': 'SSE+MOCK_FALLBACK',
            'deliveryMetrics': <String, dynamic>{'sent': 14, 'failed': 0},
          },
        ),
      );
      return;
    }
    if (options.path.contains('/admin/users')) {
      handler.resolve(
        Response<List<dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <Map<String, dynamic>>[
            <String, dynamic>{
              'id': 'u-1',
              'role': 'PROCHE',
              'status': 'ACTIVE',
              'maskedIdentifier': 'y***@amansenior.ma',
            },
          ],
        ),
      );
      return;
    }
    if (options.path.contains('/admin/audit-logs')) {
      handler.resolve(
        Response<List<dynamic>>(
          requestOptions: options,
          statusCode: 200,
          data: <Map<String, dynamic>>[
            <String, dynamic>{
              'action': 'CARE_LINK_PERMISSIONS_UPDATED',
              'actorRole': 'SENIOR',
              'createdAt': '2026-12-19T14:15:02Z',
            },
          ],
        ),
      );
      return;
    }
    handler.next(options);
  }
}

void main() {
  testWidgets('CaregiverAdherenceReportScreen renders 98% ring in dark mode', (WidgetTester tester) async {
    final Dio dio = Dio()..interceptors.add(_StubInterceptor());
    final SessionAndApiEngine api = SessionAndApiEngine(dio: dio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionAndApiEngineProvider.overrideWithValue(api),
          authSessionStateProvider.overrideWith(
            (Ref ref) => const AuthSessionState(
              isAuthenticated: true,
              userId: 'cg-1',
              role: AppUserRole.proche,
              accessToken: 'jwt',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.dark, locale: const Locale('fr')),
          home: const CaregiverAdherenceReportScreen(seniorId: 's-1', seniorName: 'Hajj Ahmed'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('98%'), findsOneWidget);
    expect(find.text('Prises suivies'), findsOneWidget);
  });

  testWidgets('AdminConsoleShell renders masked identifiers and audit trail', (WidgetTester tester) async {
    final Dio dio = Dio()..interceptors.add(_StubInterceptor());
    final SessionAndApiEngine api = SessionAndApiEngine(dio: dio);

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          sessionAndApiEngineProvider.overrideWithValue(api),
          authSessionStateProvider.overrideWith(
            (Ref ref) => const AuthSessionState(
              isAuthenticated: true,
              userId: 'admin-1',
              role: AppUserRole.admin,
              accessToken: 'jwt',
            ),
          ),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const AdminConsoleShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('UP ✓'), findsOneWidget);
    expect(find.textContaining('y***@amansenior.ma'), findsOneWidget);
    expect(find.textContaining('CARE_LINK_PERMISSIONS_UPDATED'), findsOneWidget);
  });
}
