import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/core/storage_sync/sync_and_storage_engine.dart';
import 'package:aman_senior/design_system/aman_theme.dart';
import 'package:aman_senior/features/assistance_sos/assistance_repository.dart';
import 'package:aman_senior/features/assistance_sos/help_request_screen.dart';
import 'package:aman_senior/features/pairing_permissions/pairing_hub_screen.dart';
import 'package:aman_senior/features/pairing_permissions/pairing_repository.dart';
import 'package:aman_senior/design_system/non_medical_disclaimer_card.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _FakePairingRepository implements PairingRepository {
  @override
  Future<List<CareLinkModel>> listLinks(AuthSessionState session) async => const <CareLinkModel>[];

  @override
  Future<InvitationModel> createInvitation(AuthSessionState session) async {
    return const InvitationModel(
      invitationId: 'inv-1',
      code: 'ABCD-EFGH',
      qrPayload: 'amansenior://invite?code=ABCDEFGH',
      expiresAt: '2026-12-22T12:00:00Z',
    );
  }

  @override
  Future<CareLinkModel> acceptInvitation(AuthSessionState session, String code) => throw UnimplementedError();
  @override
  Future<CareLinkModel> confirmLink(AuthSessionState session, String linkId, {required bool accept}) => throw UnimplementedError();
  @override
  Future<CareLinkModel> updatePermissions(AuthSessionState session, String linkId, CarePermissionsMatrix permissions) => throw UnimplementedError();
  @override
  Future<void> revokeLink(AuthSessionState session, String linkId) async {}
}

class _FakeAssistanceRepository extends AssistanceRepository {
  _FakeAssistanceRepository() : super(SessionAndApiEngine(), InMemoryOutboxSyncEngine());

  String? lastCategory;
  bool sosTriggered = false;
  bool canceled = false;

  @override
  Future<List<QuickContactModel>> fetchContacts(
    AuthSessionState session,
    String seniorId,
  ) async {
    return const <QuickContactModel>[
      QuickContactModel(
        caregiverId: 'cg-1',
        fullName: 'Youssef Bennani',
        relationshipLabel: 'Fils',
        phone: '+212611111111',
        whatsappUrl: 'https://wa.me/212611111111',
        escalationRank: 1,
      ),
    ];
  }

  @override
  Future<AssistanceRequestModel> createHelpRequest(
    AuthSessionState session, {
    required String category,
    String? message,
  }) async {
    lastCategory = category;
    return AssistanceRequestModel(id: 'req-1', category: category, status: 'ENVOYEE', message: message);
  }

  @override
  Future<AssistanceRequestModel> triggerSos(
    AuthSessionState session, {
    String? message,
  }) async {
    sosTriggered = true;
    return const AssistanceRequestModel(
      id: 'sos-1',
      category: 'SOS_URGENT',
      status: 'ACCEPTEE',
      acceptedByName: 'Youssef',
      isSos: true,
    );
  }

  @override
  Future<AssistanceRequestModel> updateStatus(
    AuthSessionState session,
    String requestId,
    String status,
  ) async {
    if (status == 'ANNULEE') canceled = true;
    return AssistanceRequestModel(id: requestId, category: 'SOS_URGENT', status: status, isSos: true);
  }
}

void main() {
  testWidgets(
    'HelpRequestScreen shows contacts, sends GROCERIES request, and SOS screen shows disclaimer & cancel',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final _FakeAssistanceRepository fake = _FakeAssistanceRepository();
      const AuthSessionState senior = AuthSessionState(
        isAuthenticated: true,
        userId: 'senior-1',
        fullName: 'Hajj Ahmed',
        role: AppUserRole.senior,
        disclaimerAccepted: true,
        accessToken: 'jwt',
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: <Override>[
            authSessionStateProvider.overrideWith((Ref ref) => senior),
            assistanceRepositoryProvider.overrideWithValue(fake),
          ],
          child: MaterialApp(
            theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
            home: const HelpRequestScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Youssef Bennani'), findsOneWidget);
      await tester.tap(find.text('Appeler'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.textContaining('tel:+212611111111'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(HelpRequestScreen))).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.tap(find.text('WhatsApp'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 900));
      expect(find.textContaining('wa.me/212611111111'), findsOneWidget);
      ScaffoldMessenger.of(tester.element(find.byType(HelpRequestScreen))).clearSnackBars();
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('help_card_GROCERIES')));
      await tester.tap(find.byKey(const Key('help_card_GROCERIES')));
      await tester.pumpAndSettle();
      expect(fake.lastCategory, 'GROCERIES');

      await tester.ensureVisible(find.byKey(const Key('sos_urgent_button')));
      await tester.tap(find.byKey(const Key('sos_urgent_button')));
      await tester.pumpAndSettle();

      expect(fake.sosTriggered, isTrue);
      expect(find.text("✓ Youssef s'en occupe"), findsOneWidget);
      expect(find.byType(NonMedicalDisclaimerCard), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('sos_cancel_button')));
      await tester.tap(find.byKey(const Key('sos_cancel_button')));
      await tester.pumpAndSettle();
      expect(fake.canceled, isTrue);
    },
  );

  testWidgets('PairingHubScreen renders scannable QrImageView after generating invite code', (WidgetTester tester) async {
    const AuthSessionState senior = AuthSessionState(
      isAuthenticated: true,
      userId: 'senior-1',
      fullName: 'Hajj Ahmed',
      role: AppUserRole.senior,
      accessToken: 'jwt',
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          authSessionStateProvider.overrideWith((Ref ref) => senior),
          pairingRepositoryProvider.overrideWithValue(_FakePairingRepository()),
        ],
        child: MaterialApp(
          theme: AmanTheme.build(AmanThemeVariant.light, locale: const Locale('fr')),
          home: const PairingHubScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text("Générer un code d'invitation (24h)"));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('pairing_qr_code')), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
  });
}
