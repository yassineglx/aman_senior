import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';

class LinkedSeniorSummary {
  const LinkedSeniorSummary({
    required this.seniorId,
    required this.seniorName,
    this.preferredLocale = 'fr',
    this.linkStatus = 'ACTIF',
  });

  final String seniorId;
  final String seniorName;
  final String preferredLocale;
  final String linkStatus;

  factory LinkedSeniorSummary.fromJson(Map<String, dynamic> json) {
    return LinkedSeniorSummary(
      seniorId: json['seniorId'] as String? ?? '',
      seniorName: json['seniorName'] as String? ?? 'Senior',
      preferredLocale: json['preferredLocale'] as String? ?? 'fr',
      linkStatus: json['linkStatus'] as String? ?? 'ACTIF',
    );
  }
}

class CarePermissionsView {
  const CarePermissionsView({
    required this.canViewCheckins,
    required this.canViewMedications,
    required this.canViewAppointments,
    required this.canEditReminders,
    required this.receivesAbsenceAlerts,
    required this.receivesMissedDoseAlerts,
    required this.receivesHelpRequests,
  });

  final bool canViewCheckins;
  final bool canViewMedications;
  final bool canViewAppointments;
  final bool canEditReminders;
  final bool receivesAbsenceAlerts;
  final bool receivesMissedDoseAlerts;
  final bool receivesHelpRequests;

  factory CarePermissionsView.fromJson(Map<String, dynamic> json) {
    return CarePermissionsView(
      canViewCheckins: json['canViewCheckins'] as bool? ?? false,
      canViewMedications: json['canViewMedications'] as bool? ?? false,
      canViewAppointments: json['canViewAppointments'] as bool? ?? false,
      canEditReminders: json['canEditReminders'] as bool? ?? false,
      receivesAbsenceAlerts: json['receivesAbsenceAlerts'] as bool? ?? false,
      receivesMissedDoseAlerts: json['receivesMissedDoseAlerts'] as bool? ?? false,
      receivesHelpRequests: json['receivesHelpRequests'] as bool? ?? false,
    );
  }
}

class CaregiverSeniorOverview {
  const CaregiverSeniorOverview({
    required this.seniorId,
    required this.seniorName,
    required this.grantedPermissions,
    this.todayCheckin,
    this.todayDosesSummary,
    this.upcomingMedications,
    this.upcomingAppointments,
    this.openAlerts = const <Map<String, dynamic>>[],
    this.openAssistanceRequests = const <Map<String, dynamic>>[],
    this.pauseStatus,
  });

  final String seniorId;
  final String seniorName;
  final CarePermissionsView grantedPermissions;
  final Map<String, dynamic>? todayCheckin;
  final Map<String, dynamic>? todayDosesSummary;
  final List<Map<String, dynamic>>? upcomingMedications;
  final List<Map<String, dynamic>>? upcomingAppointments;
  final List<Map<String, dynamic>> openAlerts;
  final List<Map<String, dynamic>> openAssistanceRequests;
  final Map<String, dynamic>? pauseStatus;

  factory CaregiverSeniorOverview.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>>? castListOrNull(Object? raw) {
      if (raw is! List<dynamic>) return null;
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
          .toList();
    }

    return CaregiverSeniorOverview(
      seniorId: json['seniorId'] as String? ?? '',
      seniorName: json['seniorName'] as String? ?? 'Senior',
      grantedPermissions: CarePermissionsView.fromJson(
        (json['grantedPermissions'] as Map<dynamic, dynamic>? ?? <dynamic, dynamic>{})
            .cast<String, dynamic>(),
      ),
      todayCheckin: (json['todayCheckin'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>(),
      todayDosesSummary:
          (json['todayDosesSummary'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>(),
      upcomingMedications: castListOrNull(json['upcomingMedications']),
      upcomingAppointments: castListOrNull(json['upcomingAppointments']),
      openAlerts: castListOrNull(json['openAlerts']) ?? const <Map<String, dynamic>>[],
      openAssistanceRequests:
          castListOrNull(json['openAssistanceRequests']) ?? const <Map<String, dynamic>>[],
      pauseStatus: (json['pauseStatus'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>(),
    );
  }
}

class NotificationItemModel {
  const NotificationItemModel({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.deliveryStatus,
    this.seniorId,
    this.referenceId,
    this.readAt,
    this.createdAt,
  });

  final String id;
  final String type;
  final String title;
  final String body;
  final String deliveryStatus;
  final String? seniorId;
  final String? referenceId;
  final String? readAt;
  final String? createdAt;

  bool get isUnread => readAt == null && deliveryStatus != 'READ';

  factory NotificationItemModel.fromJson(Map<String, dynamic> json) {
    return NotificationItemModel(
      id: json['id'] as String? ?? '',
      seniorId: json['seniorId'] as String?,
      type: json['type'] as String? ?? 'INFO',
      referenceId: json['referenceId'] as String?,
      title: json['title'] as String? ?? 'Notification',
      body: json['body'] as String? ?? '',
      deliveryStatus: json['deliveryStatus'] as String? ?? 'SENT',
      readAt: json['readAt'] as String?,
      createdAt: json['createdAt'] as String?,
    );
  }
}

class CaregiverRepository {
  CaregiverRepository(this._api);

  final SessionAndApiEngine _api;

  Future<List<LinkedSeniorSummary>> listLinkedSeniors(AuthSessionState session) async {
    final Response<dynamic> res = await _api.dio.get<dynamic>(
      '/api/v1/caregiver/seniors',
      options: _api.authHeaders(session.accessToken),
    );
    final List<dynamic> list = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) => LinkedSeniorSummary.fromJson(m.cast<String, dynamic>()))
        .toList();
  }

  Future<CaregiverSeniorOverview> fetchOverview(
    AuthSessionState session,
    String seniorId,
  ) async {
    final Response<Map<String, dynamic>> res = await _api.dio.get<Map<String, dynamic>>(
      '/api/v1/caregiver/seniors/$seniorId/overview',
      options: _api.authHeaders(session.accessToken),
    );
    return CaregiverSeniorOverview.fromJson(res.data ?? <String, dynamic>{});
  }

  Future<List<NotificationItemModel>> listNotifications(AuthSessionState session) async {
    final Response<dynamic> res = await _api.dio.get<dynamic>(
      '/api/v1/notifications',
      options: _api.authHeaders(session.accessToken),
    );
    final List<dynamic> list = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) => NotificationItemModel.fromJson(m.cast<String, dynamic>()))
        .toList();
  }

  Future<void> markRead(AuthSessionState session, String notificationId) async {
    await _api.dio.put<void>(
      '/api/v1/notifications/$notificationId/read',
      options: _api.authHeaders(session.accessToken),
    );
  }

  Future<void> acknowledgeAlert(AuthSessionState session, String alertId) async {
    await _api.dio.post<void>(
      '/api/v1/alerts/$alertId/acknowledge',
      options: _api.authHeaders(session.accessToken),
    );
  }

  Future<void> acceptAssistanceRequest(AuthSessionState session, String requestId) async {
    await _api.dio.put<void>(
      '/api/v1/assistance-requests/$requestId/status',
      data: const <String, Object?>{'status': 'ACCEPTEE'},
      options: _api.authHeaders(session.accessToken),
    );
  }

  Future<Map<String, dynamic>> advanceDemoClock(AuthSessionState session, int minutes) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/dev/clock/advance',
      data: <String, Object?>{'minutes': minutes},
      options: _api.authHeaders(session.accessToken),
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<Map<String, dynamic>> resetDemoClock(AuthSessionState session) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/dev/clock/reset',
      options: _api.authHeaders(session.accessToken),
    );
    return res.data ?? <String, dynamic>{};
  }

  Future<List<Map<String, dynamic>>> fetchOutboundFallbacks(AuthSessionState session) async {
    final Response<dynamic> res = await _api.dio.get<dynamic>(
      '/api/v1/dev/outbound-messages',
      options: _api.authHeaders(session.accessToken),
    );
    final List<dynamic> list = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
    return list
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) => m.cast<String, dynamic>())
        .toList();
  }
}

final Provider<CaregiverRepository> caregiverRepositoryProvider = Provider<CaregiverRepository>(
  (Ref ref) => CaregiverRepository(ref.watch(sessionAndApiEngineProvider)),
);
