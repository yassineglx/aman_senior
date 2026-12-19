import 'package:aman_senior/core/session/session_and_api_engine.dart';
import 'package:aman_senior/features/pairing_permissions/pairing_repository.dart';
import 'package:aman_senior/features/pairing_permissions/senior_caregiver_permissions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakePairingRepository implements PairingRepository {
  CarePermissionsMatrix? lastSavedPermissions;
  String? revokedLinkId;
  bool? confirmedAccept;

  @override
  Future<CareLinkModel> acceptInvitation(AuthSessionState session, String code) =>
      throw UnimplementedError();

  @override
  Future<CareLinkModel> confirmLink(AuthSessionState session, String linkId, {required bool accept}) async {
    confirmedAccept = accept;
    return CareLinkModel(
      id: linkId,
      seniorId: 's1',
      seniorName: 'Hajj Ahmed',
      caregiverId: 'c1',
      caregiverName: 'Youssef (Fils)',
      status: accept ? 'ACTIF' : 'REVOQUE',
      permissions: const CarePermissionsMatrix(),
    );
  }

  @override
  Future<InvitationModel> createInvitation(AuthSessionState session) => throw UnimplementedError();

  @override
  Future<List<CareLinkModel>> listLinks(AuthSessionState session) async => const <CareLinkModel>[];

  @override
  Future<void> revokeLink(AuthSessionState session, String linkId) async {
    revokedLinkId = linkId;
  }

  @override
  Future<CareLinkModel> updatePermissions(
    AuthSessionState session,
    String linkId,
    CarePermissionsMatrix permissions,
  ) async {
    lastSavedPermissions = permissions;
    return CareLinkModel(
      id: linkId,
      seniorId: 's1',
      seniorName: 'Hajj Ahmed',
      caregiverId: 'c1',
      caregiverName: 'Youssef (Fils)',
      status: 'ACTIF',
      permissions: permissions,
    );
  }
}

void main() {
  testWidgets('all 7 toggles start OFF, missed-dose requires med view (RG-1), and revoke requires BinaryConfirmDialog', (
    WidgetTester tester,
  ) async {
    final _FakePairingRepository fakeRepo = _FakePairingRepository();
    const CareLinkModel pendingLink = CareLinkModel(
      id: 'link-1',
      seniorId: 's1',
      seniorName: 'Hajj Ahmed',
      caregiverId: 'c1',
      caregiverName: 'Youssef (Fils)',
      status: 'EN_ATTENTE',
      permissions: CarePermissionsMatrix(),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: <Override>[
          pairingRepositoryProvider.overrideWithValue(fakeRepo),
          authSessionStateProvider.overrideWith(
            (Ref ref) => const AuthSessionState(
              isAuthenticated: true,
              userId: 's1',
              role: AppUserRole.senior,
              disclaimerAccepted: true,
              accessToken: 'tok',
            ),
          ),
        ],
        child: const MaterialApp(home: SeniorCaregiverPermissionsScreen(link: pendingLink)),
      ),
    );
    await tester.pumpAndSettle();

    // All 7 toggles render OFF ('Masqué') initially
    expect(find.text('Masqué'), findsNWidgets(7));
    expect(find.text('Accepter de vous lier avec Youssef (Fils) ?'), findsOneWidget);

    // Confirm link -> ACTIF
    await tester.tap(find.text('Oui'));
    await tester.pumpAndSettle();
    expect(fakeRepo.confirmedAccept, isTrue);

    // RG-1: tapping missed-dose while meds is OFF does NOT enable missed-dose
    await tester.ensureVisible(find.text('Alertes de prise manquée'));
    await tester.tap(find.text('Alertes de prise manquée'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastSavedPermissions, isNull);

    // Enable meds -> missed-dose unlocks and can be toggled ON
    await tester.ensureVisible(find.text('Voir mes médicaments'));
    await tester.tap(find.text('Voir mes médicaments'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastSavedPermissions?.canViewMedications, isTrue);

    await tester.ensureVisible(find.text('Alertes de prise manquée'));
    await tester.tap(find.text('Alertes de prise manquée'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastSavedPermissions?.receivesMissedDoseAlerts, isTrue);

    // Disabling meds auto-forces receivesMissedDoseAlerts OFF!
    await tester.ensureVisible(find.text('Voir mes médicaments'));
    await tester.tap(find.text('Voir mes médicaments'));
    await tester.pumpAndSettle();
    expect(fakeRepo.lastSavedPermissions?.canViewMedications, isFalse);
    expect(fakeRepo.lastSavedPermissions?.receivesMissedDoseAlerts, isFalse);

    // Revoke requires explicit BinaryConfirmDialog confirmation
    await tester.ensureVisible(find.text('Révoquer ce proche'));
    await tester.tap(find.text('Révoquer ce proche'));
    await tester.pumpAndSettle();
    expect(find.text('Oui, révoquer'), findsOneWidget);
    expect(fakeRepo.revokedLinkId, isNull);

    await tester.tap(find.text('Oui, révoquer'));
    await tester.pumpAndSettle();
    expect(fakeRepo.revokedLinkId, equals('link-1'));
  });
}
