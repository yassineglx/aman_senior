import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/storage_sync/sync_and_storage_engine.dart';

class QuickContactModel {
  const QuickContactModel({
    required this.caregiverId,
    required this.fullName,
    required this.relationshipLabel,
    required this.phone,
    required this.whatsappUrl,
    required this.escalationRank,
  });

  final String caregiverId;
  final String fullName;
  final String relationshipLabel;
  final String phone;
  final String whatsappUrl;
  final int escalationRank;

  factory QuickContactModel.fromJson(Map<String, dynamic> json) {
    final String phone = json['phone'] as String? ?? '';
    final String cleanDigits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    return QuickContactModel(
      caregiverId: json['caregiverId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? 'Proche',
      relationshipLabel: json['relationshipLabel'] as String? ?? 'Famille',
      phone: phone,
      whatsappUrl: json['whatsappUrl'] as String? ?? 'https://wa.me/$cleanDigits',
      escalationRank: (json['escalationRank'] as num?)?.toInt() ?? 1,
    );
  }
}

class AssistanceRequestModel {
  const AssistanceRequestModel({
    required this.id,
    required this.category,
    required this.status,
    this.seniorId,
    this.message,
    this.acceptedByName,
    this.isSos = false,
    this.createdAtUtc,
  });

  final String id;
  final String category;
  final String status;
  final String? seniorId;
  final String? message;
  final String? acceptedByName;
  final bool isSos;
  final DateTime? createdAtUtc;

  factory AssistanceRequestModel.fromJson(Map<String, dynamic> json) {
    final String category = json['category'] as String? ?? 'OTHER';
    return AssistanceRequestModel(
      id: json['id'] as String? ?? 'local-req',
      seniorId: json['seniorId'] as String?,
      category: category,
      status: json['status'] as String? ?? 'ENVOYEE',
      message: json['message'] as String?,
      acceptedByName: json['acceptedByName'] as String?,
      isSos: (json['isSos'] as bool?) ?? (category == 'SOS_URGENT' || category == 'SOS'),
      createdAtUtc: json['createdAtUtc'] != null
          ? DateTime.tryParse(json['createdAtUtc'] as String)?.toUtc()
          : null,
    );
  }
}

class AssistanceRepository {
  AssistanceRepository(this._api, this._outbox);

  final SessionAndApiEngine _api;
  final SyncAndStorageEngine _outbox;

  final Map<String, List<QuickContactModel>> _cachedContacts = <String, List<QuickContactModel>>{};

  Future<List<QuickContactModel>> fetchContacts(
    AuthSessionState session,
    String seniorId,
  ) async {
    try {
      final Response<dynamic> res = await _api.dio.get<dynamic>(
        '/api/v1/seniors/$seniorId/contacts',
        options: _api.authHeaders(session.accessToken),
      );
      final List<dynamic> raw = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
      final List<QuickContactModel> contacts = raw
          .whereType<Map<dynamic, dynamic>>()
          .map((Map<dynamic, dynamic> m) => QuickContactModel.fromJson(m.cast<String, dynamic>()))
          .toList()
        ..sort((QuickContactModel a, QuickContactModel b) => a.escalationRank.compareTo(b.escalationRank));
      _cachedContacts[seniorId] = contacts;
      return contacts;
    } catch (_) {
      return _cachedContacts[seniorId] ?? <QuickContactModel>[];
    }
  }

  Future<List<AssistanceRequestModel>> fetchRequests(AuthSessionState session) async {
    final Response<dynamic> res = await _api.dio.get<dynamic>(
      '/api/v1/assistance-requests',
      options: _api.authHeaders(session.accessToken),
    );
    final List<dynamic> raw = res.data is List<dynamic> ? res.data as List<dynamic> : <dynamic>[];
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) => AssistanceRequestModel.fromJson(m.cast<String, dynamic>()))
        .toList();
  }

  Future<AssistanceRequestModel> createHelpRequest(
    AuthSessionState session, {
    required String category,
    String? message,
  }) async {
    final Map<String, Object?> payload = <String, Object?>{
      'category': category,
      if (message != null && message.trim().isNotEmpty) 'message': message.trim(),
    };
    try {
      final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/assistance-requests',
        data: payload,
        options: _api.authHeaders(session.accessToken),
      );
      if (res.data != null) {
        return AssistanceRequestModel.fromJson(res.data!);
      }
    } catch (_) {
      await _outbox.enqueueMutation(
        OutboxMutation(
          idempotencyKey: 'help-$category-${DateTime.now().millisecondsSinceEpoch}',
          endpoint: '/api/v1/assistance-requests',
          method: 'POST',
          payload: payload,
          clientTimestampUtc: DateTime.now().toUtc(),
        ),
      );
    }
    return AssistanceRequestModel(
      id: 'local-help',
      category: category,
      status: 'ENVOYEE',
      message: message,
      createdAtUtc: DateTime.now().toUtc(),
    );
  }

  Future<AssistanceRequestModel> triggerSos(
    AuthSessionState session, {
    String? message,
  }) async {
    final Map<String, Object?> payload = <String, Object?>{
      'message': (message == null || message.trim().isEmpty)
          ? 'SOS urgent déclenché depuis Aman Senior'
          : message.trim(),
    };
    try {
      final Response<Map<String, dynamic>> res = await _api.dio.post<Map<String, dynamic>>(
        '/api/v1/sos',
        data: payload,
        options: _api.authHeaders(session.accessToken),
      );
      if (res.data != null) {
        return AssistanceRequestModel.fromJson(res.data!);
      }
    } catch (_) {
      await _outbox.enqueueMutation(
        OutboxMutation(
          idempotencyKey: 'sos-${DateTime.now().millisecondsSinceEpoch}',
          endpoint: '/api/v1/sos',
          method: 'POST',
          payload: payload,
          clientTimestampUtc: DateTime.now().toUtc(),
        ),
      );
    }
    return AssistanceRequestModel(
      id: 'local-sos',
      category: 'SOS_URGENT',
      status: 'ENVOYEE',
      isSos: true,
      message: payload['message'] as String?,
      createdAtUtc: DateTime.now().toUtc(),
    );
  }

  Future<AssistanceRequestModel> updateStatus(
    AuthSessionState session,
    String requestId,
    String status,
  ) async {
    final Response<Map<String, dynamic>> res = await _api.dio.put<Map<String, dynamic>>(
      '/api/v1/assistance-requests/$requestId/status',
      data: <String, Object?>{'status': status},
      options: _api.authHeaders(session.accessToken),
    );
    return AssistanceRequestModel.fromJson(
      res.data ?? <String, dynamic>{'id': requestId, 'status': status},
    );
  }
}

Future<void> triggerContactLinkFeedback(
  BuildContext context, {
  required String actionLabel,
  required String uri,
}) async {
  final Uri? parsed = Uri.tryParse(uri);
  bool launched = false;
  if (parsed != null) {
    try {
      launched = await launchUrl(parsed, mode: LaunchMode.externalApplication)
          .timeout(const Duration(milliseconds: 800));
    } catch (_) {
      launched = false;
    }
  }
  if (!launched) {
    unawaited(Clipboard.setData(ClipboardData(text: uri)));
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$actionLabel : $uri (copié)')),
      );
    }
  }
}

final Provider<AssistanceRepository> assistanceRepositoryProvider = Provider<AssistanceRepository>(
  (Ref ref) => AssistanceRepository(
    ref.watch(sessionAndApiEngineProvider),
    ref.watch(syncAndStorageEngineProvider),
  ),
);
