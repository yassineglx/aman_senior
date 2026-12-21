import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/storage_sync/sync_and_storage_engine.dart';
import '../../core/voice_a11y/digit_normalizer.dart';

class MedicationModel {
  const MedicationModel({
    required this.id,
    required this.name,
    this.dosageNote,
    this.optionalNote,
    required this.formIconKey,
    this.frequencyType = 'DAILY',
    this.daysOfWeek = const <int>[],
    this.intervalHours,
    required this.timesOfDay,
    this.startDate,
    this.endDate,
    this.graceMinutes = 60,
    this.snoozeMinutes = 10,
    this.ringtoneKey = 'classic_bell',
    this.notifyCaregiversOnMissed = true,
    this.lastModifiedByCaregiver = false,
    this.version = 1,
    this.conflictDetected = false,
  });

  factory MedicationModel.fromJson(Map<String, dynamic> json) {
    final List<int> parsedDays = (json['daysOfWeek'] as List<dynamic>? ?? const <dynamic>[])
        .map((dynamic e) => (e is num) ? e.toInt() : int.tryParse(e.toString()))
        .whereType<int>()
        .toList();
    return MedicationModel(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Médicament',
      dosageNote: json['dosageNote'] as String?,
      optionalNote: json['optionalNote'] as String?,
      formIconKey: json['formIconKey'] as String? ?? 'TABLET_ROUND',
      frequencyType: (json['frequencyType'] as String? ?? 'DAILY').toUpperCase(),
      daysOfWeek: parsedDays,
      intervalHours: (json['intervalHours'] as num?)?.toInt(),
      timesOfDay: (json['timesOfDay'] as List<dynamic>? ?? <dynamic>['08:00'])
          .map((dynamic e) => e.toString())
          .toList(),
      startDate: json['startDate'] as String?,
      endDate: json['endDate'] as String?,
      graceMinutes: (json['graceMinutes'] as num?)?.toInt() ?? 60,
      snoozeMinutes: (json['snoozeMinutes'] as num?)?.toInt() ?? 10,
      ringtoneKey: json['ringtoneKey'] as String? ?? 'classic_bell',
      notifyCaregiversOnMissed: json['notifyCaregiversOnMissed'] as bool? ?? true,
      lastModifiedByCaregiver: json['lastModifiedByCaregiver'] as bool? ?? false,
      version: (json['version'] as num?)?.toInt() ?? 1,
      conflictDetected: json['conflictDetected'] as bool? ?? false,
    );
  }

  final String id;
  final String name;
  final String? dosageNote;
  final String? optionalNote;
  final String formIconKey;
  final String frequencyType;
  final List<int> daysOfWeek;
  final int? intervalHours;
  final List<String> timesOfDay;
  final String? startDate;
  final String? endDate;
  final int graceMinutes;
  final int snoozeMinutes;
  final String ringtoneKey;
  final bool notifyCaregiversOnMissed;
  final bool lastModifiedByCaregiver;
  final int version;
  final bool conflictDetected;
}

class MedicationUpsertInput {
  const MedicationUpsertInput({
    required this.name,
    this.dosageNote,
    this.optionalNote,
    required this.formIconKey,
    this.frequencyType = 'DAILY',
    this.daysOfWeek = const <int>[],
    this.intervalHours,
    required this.timesOfDay,
    this.startDate,
    this.endDate,
    this.graceMinutes = 60,
    this.snoozeMinutes = 10,
    this.ringtoneKey = 'classic_bell',
    this.notifyCaregiversOnMissed = true,
  });

  final String name;
  final String? dosageNote;
  final String? optionalNote;
  final String formIconKey;
  final String frequencyType;
  final List<int> daysOfWeek;
  final int? intervalHours;
  final List<String> timesOfDay;
  final String? startDate;
  final String? endDate;
  final int graceMinutes;
  final int snoozeMinutes;
  final String ringtoneKey;
  final bool notifyCaregiversOnMissed;

  Map<String, Object?> toCreateJson() {
    final List<String> normalizedTimes = timesOfDay
        .map((String t) => DigitNormalizer.toAsciiDigits(t).trim())
        .where((String t) => t.isNotEmpty)
        .toList();
    final String? cleanDosage = dosageNote?.trim();
    final String? cleanOptional = optionalNote?.trim();
    return <String, Object?>{
      'name': name.trim(),
      'dosageNote': (cleanDosage == null || cleanDosage.isEmpty) ? null : cleanDosage,
      'optionalNote': (cleanOptional == null || cleanOptional.isEmpty) ? null : cleanOptional,
      'formIconKey': formIconKey.toUpperCase(),
      'frequencyType': frequencyType.toUpperCase(),
      if (daysOfWeek.isNotEmpty) 'daysOfWeek': daysOfWeek,
      if (intervalHours != null) 'intervalHours': intervalHours,
      'timesOfDay': normalizedTimes.isEmpty ? <String>['08:00'] : normalizedTimes,
      if (startDate != null && startDate!.trim().isNotEmpty) 'startDate': startDate!.trim(),
      if (endDate != null && endDate!.trim().isNotEmpty) 'endDate': endDate!.trim(),
      'graceMinutes': graceMinutes,
      'snoozeMinutes': snoozeMinutes,
      'ringtoneKey': ringtoneKey,
      'notifyCaregiversOnMissed': notifyCaregiversOnMissed,
    };
  }

  Map<String, Object?> toUpdateJson({int? expectedVersion}) {
    final Map<String, Object?> data = toCreateJson();
    data['dosageNote'] = dosageNote?.trim() ?? '';
    data['optionalNote'] = optionalNote?.trim() ?? '';
    if (endDate == null || endDate!.trim().isEmpty) {
      data['clearEndDate'] = true;
    }
    if (expectedVersion != null) {
      data['expectedVersion'] = expectedVersion;
    }
    data['clientUpdatedAt'] = DateTime.now().toUtc().toIso8601String();
    return data;
  }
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
    this.remindOffsetsMinutes = const <int>[1440, 120],
    this.lastModifiedByCaregiver = false,
    this.version = 1,
    this.conflictDetected = false,
  });

  factory AppointmentModel.fromJson(Map<String, dynamic> json) {
    final List<int> offsets =
        (json['remindOffsetsMinutes'] as List<dynamic>? ?? const <dynamic>[1440, 120])
            .map((dynamic e) => (e is num) ? e.toInt() : int.tryParse(e.toString()))
            .whereType<int>()
            .toList();
    return AppointmentModel(
      id: json['id'] as String? ?? '',
      scheduledAtUtc: DateTime.parse(json['scheduledAt'] as String).toUtc(),
      location: json['location'] as String? ?? '',
      motif: json['motif'] as String? ?? '',
      status: json['status'] as String? ?? 'PLANIFIE',
      remindOffsetsMinutes: offsets.isEmpty ? const <int>[1440, 120] : offsets,
      lastModifiedByCaregiver: json['lastModifiedByCaregiver'] as bool? ?? false,
      version: (json['version'] as num?)?.toInt() ?? 1,
      conflictDetected: json['conflictDetected'] as bool? ?? false,
    );
  }

  final String id;
  final DateTime scheduledAtUtc;
  final String location;
  final String motif;
  final String status;
  final List<int> remindOffsetsMinutes;
  final bool lastModifiedByCaregiver;
  final int version;
  final bool conflictDetected;
}

class AppointmentUpsertInput {
  const AppointmentUpsertInput({
    required this.scheduledAtUtc,
    required this.motif,
    required this.location,
    this.remindOffsetsMinutes = const <int>[1440, 120],
    this.status = 'PLANIFIE',
  });

  final DateTime scheduledAtUtc;
  final String motif;
  final String location;
  final List<int> remindOffsetsMinutes;
  final String status;

  Map<String, Object?> toCreateJson() {
    return <String, Object?>{
      'scheduledAt': scheduledAtUtc.toUtc().toIso8601String(),
      'motif': motif.trim(),
      'location': location.trim(),
      'remindOffsetsMinutes': remindOffsetsMinutes,
    };
  }

  Map<String, Object?> toUpdateJson({int? expectedVersion}) {
    final Map<String, Object?> data = toCreateJson();
    data['status'] = status.toUpperCase();
    if (expectedVersion != null) {
      data['expectedVersion'] = expectedVersion;
    }
    data['clientUpdatedAt'] = DateTime.now().toUtc().toIso8601String();
    return data;
  }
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
  Future<List<MedicationModel>> fetchMedications(AuthSessionState session, String seniorId);
  Future<List<AppointmentModel>> fetchAppointments(AuthSessionState session, String seniorId);
  Future<MedicationModel> createMedication(
    AuthSessionState session,
    String seniorId,
    MedicationUpsertInput input,
  );
  Future<MedicationModel> updateMedication(
    AuthSessionState session,
    String medicationId,
    MedicationUpsertInput input, {
    int? expectedVersion,
  });
  Future<void> deleteMedication(AuthSessionState session, String medicationId);
  Future<AppointmentModel> createAppointment(
    AuthSessionState session,
    String seniorId,
    AppointmentUpsertInput input,
  );
  Future<AppointmentModel> updateAppointment(
    AuthSessionState session,
    String appointmentId,
    AppointmentUpsertInput input, {
    int? expectedVersion,
  });
  Future<void> cancelAppointment(AuthSessionState session, String appointmentId);
  Future<DoseEventModel> markTaken(AuthSessionState session, DoseEventModel dose);
  Future<DoseEventModel> snooze(AuthSessionState session, DoseEventModel dose);
}

class HttpScheduleRepository implements ScheduleRepository {
  HttpScheduleRepository(this._api, this._sync);

  final SessionAndApiEngine _api;
  final SyncAndStorageEngine _sync;

  @override
  Future<List<MedicationModel>> fetchMedications(AuthSessionState session, String seniorId) async {
    final Response<List<dynamic>> medRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/medications',
      options: _api.authHeaders(session.accessToken),
    );
    return (medRes.data ?? <dynamic>[])
        .map((dynamic e) => MedicationModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
        .toList();
  }

  @override
  Future<List<AppointmentModel>> fetchAppointments(AuthSessionState session, String seniorId) async {
    final Response<List<dynamic>> apptRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/appointments',
      options: _api.authHeaders(session.accessToken),
    );
    return (apptRes.data ?? <dynamic>[])
        .map((dynamic e) => AppointmentModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
        .toList();
  }

  @override
  Future<ScheduleSnapshot> fetchSnapshot(AuthSessionState session, String seniorId) async {
    final List<MedicationModel> meds = await fetchMedications(session, seniorId);
    final Response<List<dynamic>> doseRes = await _api.dio.get<List<dynamic>>(
      '/api/v1/seniors/$seniorId/doses',
      options: _api.authHeaders(session.accessToken),
    );
    final List<AppointmentModel> appts = await fetchAppointments(session, seniorId);
    return ScheduleSnapshot(
      medications: meds,
      doses: (doseRes.data ?? <dynamic>[])
          .map((dynamic e) => DoseEventModel.fromJson((e as Map<dynamic, dynamic>).cast<String, dynamic>()))
          .toList(),
      appointments: appts,
    );
  }

  @override
  Future<MedicationModel> createMedication(
    AuthSessionState session,
    String seniorId,
    MedicationUpsertInput input,
  ) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/seniors/$seniorId/medications',
      data: input.toCreateJson(),
      options: _api.authHeaders(session.accessToken),
    );
    return MedicationModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<MedicationModel> updateMedication(
    AuthSessionState session,
    String medicationId,
    MedicationUpsertInput input, {
    int? expectedVersion,
  }) async {
    final Response<Map<String, dynamic>> res = await _api.dio.put<Map<String, dynamic>>(
      '/api/v1/medications/$medicationId',
      data: input.toUpdateJson(expectedVersion: expectedVersion),
      options: _api.authHeaders(session.accessToken),
    );
    return MedicationModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<void> deleteMedication(AuthSessionState session, String medicationId) async {
    await _api.dio.delete<void>(
      '/api/v1/medications/$medicationId',
      options: _api.authHeaders(session.accessToken),
    );
  }

  @override
  Future<AppointmentModel> createAppointment(
    AuthSessionState session,
    String seniorId,
    AppointmentUpsertInput input,
  ) async {
    final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
      '/api/v1/seniors/$seniorId/appointments',
      data: input.toCreateJson(),
      options: _api.authHeaders(session.accessToken),
    );
    return AppointmentModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<AppointmentModel> updateAppointment(
    AuthSessionState session,
    String appointmentId,
    AppointmentUpsertInput input, {
    int? expectedVersion,
  }) async {
    final Response<Map<String, dynamic>> res = await _api.dio.put<Map<String, dynamic>>(
      '/api/v1/appointments/$appointmentId',
      data: input.toUpdateJson(expectedVersion: expectedVersion),
      options: _api.authHeaders(session.accessToken),
    );
    return AppointmentModel.fromJson(res.data ?? <String, dynamic>{});
  }

  @override
  Future<void> cancelAppointment(AuthSessionState session, String appointmentId) async {
    await _api.dio.delete<void>(
      '/api/v1/appointments/$appointmentId',
      options: _api.authHeaders(session.accessToken),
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
