import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/digit_normalizer.dart';

class CarePermissionsMatrix {
  const CarePermissionsMatrix({
    this.canViewCheckins = false,
    this.canViewMedications = false,
    this.canViewAppointments = false,
    this.canEditReminders = false,
    this.receivesAbsenceAlerts = false,
    this.receivesMissedDoseAlerts = false,
    this.receivesHelpRequests = false,
    this.escalationRank = 1,
  });

  factory CarePermissionsMatrix.fromJson(Map<String, dynamic> json) {
    final bool viewMeds = json['canViewMedications'] as bool? ?? false;
    return CarePermissionsMatrix(
      canViewCheckins: json['canViewCheckins'] as bool? ?? false,
      canViewMedications: viewMeds,
      canViewAppointments: json['canViewAppointments'] as bool? ?? false,
      canEditReminders: json['canEditReminders'] as bool? ?? false,
      receivesAbsenceAlerts: json['receivesAbsenceAlerts'] as bool? ?? false,
      receivesMissedDoseAlerts: viewMeds && (json['receivesMissedDoseAlerts'] as bool? ?? false),
      receivesHelpRequests: json['receivesHelpRequests'] as bool? ?? false,
      escalationRank: (json['escalationRank'] as num?)?.toInt() ?? 1,
    );
  }

  final bool canViewCheckins;
  final bool canViewMedications;
  final bool canViewAppointments;
  final bool canEditReminders;
  final bool receivesAbsenceAlerts;
  final bool receivesMissedDoseAlerts;
  final bool receivesHelpRequests;
  final int escalationRank;

  /// Enforces RG-1 structurally: receivesMissedDoseAlerts MUST be false whenever canViewMedications is false.
  CarePermissionsMatrix copyWith({
    bool? canViewCheckins,
    bool? canViewMedications,
    bool? canViewAppointments,
    bool? canEditReminders,
    bool? receivesAbsenceAlerts,
    bool? receivesMissedDoseAlerts,
    bool? receivesHelpRequests,
    int? escalationRank,
  }) {
    final bool nextMeds = canViewMedications ?? this.canViewMedications;
    final bool nextMissed = nextMeds && (receivesMissedDoseAlerts ?? this.receivesMissedDoseAlerts);
    return CarePermissionsMatrix(
      canViewCheckins: canViewCheckins ?? this.canViewCheckins,
      canViewMedications: nextMeds,
      canViewAppointments: canViewAppointments ?? this.canViewAppointments,
      canEditReminders: canEditReminders ?? this.canEditReminders,
      receivesAbsenceAlerts: receivesAbsenceAlerts ?? this.receivesAbsenceAlerts,
      receivesMissedDoseAlerts: nextMissed,
      receivesHelpRequests: receivesHelpRequests ?? this.receivesHelpRequests,
      escalationRank: (escalationRank ?? this.escalationRank).clamp(1, 5),
    );
  }

  Map<String, Object?> toJson() => <String, Object?>{
        'canViewCheckins': canViewCheckins,
        'canViewMedications': canViewMedications,
        'canViewAppointments': canViewAppointments,
        'canEditReminders': canEditReminders,
        'receivesAbsenceAlerts': receivesAbsenceAlerts,
        'receivesMissedDoseAlerts': canViewMedications && receivesMissedDoseAlerts,
        'receivesHelpRequests': receivesHelpRequests,
        'escalationRank': escalationRank,
      };
}

class CareLinkModel {
  const CareLinkModel({
    required this.id,
    required this.seniorId,
    required this.seniorName,
    required this.caregiverId,
    required this.caregiverName,
    required this.status,
    required this.permissions,
  });

  factory CareLinkModel.fromJson(Map<String, dynamic> json) {
    final Map<String, dynamic> perms =
        (json['permissions'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{}).cast<String, dynamic>();
    return CareLinkModel(
      id: json['id'] as String,
      seniorId: json['seniorId'] as String,
      seniorName: json['seniorName'] as String? ?? 'Senior',
      caregiverId: json['caregiverId'] as String,
      caregiverName: json['caregiverName'] as String? ?? 'Proche',
      status: json['status'] as String? ?? 'EN_ATTENTE',
      permissions: CarePermissionsMatrix.fromJson(perms),
    );
  }

  final String id;
  final String seniorId;
  final String seniorName;
  final String caregiverId;
  final String caregiverName;
  final String status;
  final CarePermissionsMatrix permissions;
}

class InvitationModel {
  const InvitationModel({
    required this.invitationId,
    required this.code,
    required this.qrPayload,
    required this.expiresAt,
  });

  factory InvitationModel.fromJson(Map<String, dynamic> json) {
    return InvitationModel(
      invitationId: json['invitationId'] as String? ?? '',
      code: json['code'] as String? ?? '',
      qrPayload: json['qrPayload'] as String? ?? '',
      expiresAt: json['expiresAt'] as String? ?? '',
    );
  }

  final String invitationId;
  final String code;
  final String qrPayload;
  final String expiresAt;
}

abstract interface class PairingRepository {
  Future<List<CareLinkModel>> listLinks(AuthSessionState session);
  Future<InvitationModel> createInvitation(AuthSessionState session);
  Future<CareLinkModel> acceptInvitation(AuthSessionState session, String code);
  Future<CareLinkModel> confirmLink(AuthSessionState session, String linkId, {required bool accept});
  Future<CareLinkModel> updatePermissions(AuthSessionState session, String linkId, CarePermissionsMatrix permissions);
  Future<void> revokeLink(AuthSessionState session, String linkId);
}

class HttpPairingRepository implements PairingRepository {
  HttpPairingRepository(this._api);

  final SessionAndApiEngine _api;

  @override
  Future<List<CareLinkModel>> listLinks(AuthSessionState session) async {
    final Response<List<dynamic>> res = await _api.dio.get<List<dynamic>>(
      '/api/v1/links',
      options: _api.authHeaders(session.accessToken),
    );
    return (res.data ?? <dynamic>[])
        .map((dynamic e) => CareLinkModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
        .toList();
  }

  @override
  Future<InvitationModel> createInvitation(AuthSessionState session) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/invitations',
      options: _api.authHeaders(session.accessToken),
    );
    return InvitationModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<CareLinkModel> acceptInvitation(AuthSessionState session, String code) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/invitations/accept',
      data: <String, Object?>{'code': DigitNormalizer.toAsciiDigits(code.trim().toUpperCase())},
      options: _api.authHeaders(session.accessToken),
    );
    return CareLinkModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<CareLinkModel> confirmLink(AuthSessionState session, String linkId, {required bool accept}) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/links/$linkId/confirm',
      data: <String, Object?>{'accept': accept},
      options: _api.authHeaders(session.accessToken),
    );
    return CareLinkModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<CareLinkModel> updatePermissions(
    AuthSessionState session,
    String linkId,
    CarePermissionsMatrix permissions,
  ) async {
    final Response<Map<String, dynamic>> res = await _api.dio.put<Map<String, dynamic>>(
      '/api/v1/links/$linkId/permissions',
      data: permissions.toJson(),
      options: _api.authHeaders(session.accessToken),
    );
    return CareLinkModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<void> revokeLink(AuthSessionState session, String linkId) async {
    await _api.dio.delete<void>(
      '/api/v1/links/$linkId',
      options: _api.authHeaders(session.accessToken),
    );
  }
}

final Provider<PairingRepository> pairingRepositoryProvider = Provider<PairingRepository>(
  (Ref ref) => HttpPairingRepository(ref.watch(sessionAndApiEngineProvider)),
);
