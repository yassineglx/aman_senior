import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/storage_sync/sync_and_storage_engine.dart';

class MedicationModel {
  const MedicationModel({
    required this.id,
    required this.name,
    this.dosageNote,
    required this.formIconKey,
    required this.timesOfDay,
    this.lastModifiedByCaregiver = false,
    this.snoozeMinutes = 10,
  });

  factory MedicationModel.fromJson(Map<String, dynamic> json) {
    return MedicationModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Médicament',
      dosageNote: json['dosageNote'] as String?,
      formIconKey: json['formIconKey'] as String? ?? 'TABLET_ROUND',
      timesOfDay: (json['timesOfDay'] as List<dynamic>? ?? <dynamic>['08:00'])
          .map((dynamic e) => e.toString())
          .toList(),
      lastModifiedByCaregiver: json['lastModifiedByCaregiver'] as bool? ?? false,
      snoozeMinutes: (json['snoozeMinutes'] as num?)?.toInt() ?? 10,
    );
  }

  final String id;
  final String name;
  final String? dosageNote;
  final String formIconKey;
  final List<String> timesOfDay;
  final bool lastModifiedByCaregiver;
  final int snoozeMinutes;
}

class DoseEventModel {
  const DoseEventModel({
    required this.id,
    required this.medicationId,
    required this.scheduledAtUtc,
    required this.status,
    this.snoozeCount = 0,
  });

  factory DoseEventModel.fromJson(Map<String, dynamic> json) {
    return DoseEventModel(
      id: json['id'] as String? ?? '',
      medicationId: json['medicationId'] as String? ?? '',
      scheduledAtUtc: DateTime.parse(json['scheduledAt'] as String).toUtc(),
      status: json['status'] as String? ?? 'PLANIFIEE',
      snoozeCount: (json['snoozeCount'] as num?)?.toInt() ?? 0,
    );
  }

  final String id;
  final String medicationId;
  final DateTime scheduledAtUtc;
  final String status;
  final int snoozeCount;

  bool get isTaken => status == 'PRISE';
}

class AppointmentModel {
  const AppointmentModel({
    required this.id,
    required this.scheduledAtUtc,
    required this.location,
    required this.motif,
    required this.status,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    return AppointmentModel(
      id: json['id'] as String? ?? '',
      scheduledAtUtc: DateTime.parse(json['scheduledAt'] as String).toUtc(),
      location: json['location'] as String? ?? '',
      motif: json['motif'] as String? ?? '',
      status: json['status'] as String? ?? 'PLANIFIE',
    );
  }

  final String id;
  final DateTime scheduledAtUtc;
  final String location;
  final String motif;
  final String status;
}

class ScheduleSnapshot {
  const ScheduleSnapshot({
    required this.medications,
    required this.doses,
    required this.appointments,
  });

  final List<MedicationModel> medications;
  final List<DoseEventModel> doses;
  final List<AppointmentModel> appointments;
}

abstract interface class ScheduleRepository {
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId);
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose);
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose);
}

class HttpScheduleRepository implements ScheduleRepository {
  HttpScheduleRepository(this._api, this._sync);

  final SessionAndApiEngine _api;
  final SyncAndStorageEngine _sync;

  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async {
    final Response<List<dynamic>> medRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/medications',
      options: _api.authHeaders(session.accessToken),
    );
    final Response<List<dynamic>> doseRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/doses',
      options: _api.authHeaders(session.accessToken),
    );
    final Response<List<dynamic>> apptRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/appointments',
      options: _api.authHeaders(session.accessToken),
    );
    return ScheduleSnapshot(
      medications: (medRes.data ?? <dynamic>[])
          .map((dynamic e) => MedicationModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
          .toList(),
      doses: (doseRes.data ?? <dynamic>[])
          .map((dynamic e) => DoseEventModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
          .toList(),
      appointments: (apptRes.data ?? <dynamic>[])
          .map((dynamic e) => AppointmentModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
          .toList(),
    );
  }

  @override
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose) async {
    try {
      final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/doses/taken',
        data: <String, Object?>{
          'medicationId': dose.medicationId,
          'scheduledAt': dose.scheduledAtUtc.toIso8601String(),
          'actionAt': DateTime.now().toUtc().toIso8601String(),
        },
        options: _api.authHeaders(session.accessToken),
      );
      return DoseEventModel.fromJson(res.data ?? <String, dynamic>{});
    } catch (_) {
      await _sync.enqueueMutation(
        OutboxMutation(
          idempotencyKey: 'taken:${dose.medicationId}:${dose.scheduledAtUtc.toIso8601String()}',
          endpoint: '/api/v1/doses/taken',
          method: 'POST',
          payload: <String, Object?>{
            'medicationId': dose.medicationId,
            'scheduledAt': dose.scheduledAtUtc.toIso8601String(),
          },
          clientTimestampUtc: DateTime.now().toUtc(),
        ),
      );
      return DoseEventModel(
        id: dose.id,
        medicationId: dose.medicationId,
        scheduledAtUtc: dose.scheduledAtUtc,
        status: 'PRISE',
        snoozeCount: dose.snoozeCount,
      );
    }
  }

  @override
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/doses/snooze',
      data: <String, Object?>{
        'medicationId': dose.medicationId,
        'scheduledAt': dose.scheduledAtUtc.toIso8601String(),
      },
      options: _api.authHeaders(session.accessToken),
    );
    return DoseEventModel.fromJson(res.data ?? <String, dynamic>{});
  }
}

final Provider<ScheduleRepository> scheduleRepositoryProvider = Provider<ScheduleRepository>(
  (Ref ref) => HttpScheduleRepository(
    ref.watch(sessionAndApiEngineProvider),
    ref.watch(syncAndStorageEngineProvider),
  ),
);
