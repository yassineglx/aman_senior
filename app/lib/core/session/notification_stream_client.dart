import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'session_and_api_engine.dart';

class LiveNotificationEvent {
  const LiveNotificationEvent({
    required this.eventName,
    required this.data,
  });

  final String eventName;
  final Map<String, dynamic> data;
}

/// Cross-platform SSE client (Android, iOS & Web Fetch streaming via Dio — zero dart:html dependency).
class NotificationStreamClient {
  NotificationStreamClient(this._api);

  final SessionAndApiEngine _api;

  Stream<LiveNotificationEvent> subscribe(
    AuthSessionState session, {
    CancelToken? cancelToken,
  }) async* {
    if (!session.isAuthenticated || session.accessToken == null) return;
    try {
      final Response<ResponseBody> response = await _api.dio.get<ResponseBody>(
        '/api/v1/notifications/stream',
        cancelToken: cancelToken,
        options: Options(
          responseType: ResponseType.stream,
          receiveTimeout: Duration.zero,
          headers: <String, Object?>{
            'Accept': 'text/event-stream',
            'Cache-Control': 'no-cache',
            'Authorization': 'Bearer ${session.accessToken}',
          },
        ),
      );
      final ResponseBody? body = response.data;
      if (body == null) return;

      String currentEvent = 'message';
      final StringBuffer dataBuffer = StringBuffer();
      final Stream<String> lines = body.stream
          .map<List<int>>((Uint8List chunk) => chunk)
          .transform(utf8.decoder)
          .transform(const LineSplitter());

      await for (final String line in lines) {
        if (cancelToken?.isCancelled == true) break;
        if (line.startsWith('event:')) {
          currentEvent = line.substring(6).trim();
        } else if (line.startsWith('data:')) {
          dataBuffer.write(line.substring(5).trim());
        } else if (line.isEmpty && dataBuffer.isNotEmpty) {
          final String raw = dataBuffer.toString();
          dataBuffer.clear();
          Map<String, dynamic> parsed = <String, dynamic>{};
          try {
            final dynamic decoded = jsonDecode(raw);
            if (decoded is Map<dynamic, dynamic>) {
              parsed = decoded.cast<String, dynamic>();
            }
          } catch (_) {
            parsed = <String, dynamic>{'raw': raw};
          }
          yield LiveNotificationEvent(eventName: currentEvent, data: parsed);
          currentEvent = 'message';
        }
      }
    } catch (_) {
      // Gracefully ends stream when offline, logged out, or backend restarts.
    }
  }
}

final Provider<NotificationStreamClient> notificationStreamClientProvider =
    Provider<NotificationStreamClient>(
  (Ref ref) => NotificationStreamClient(ref.watch(sessionAndApiEngineProvider)),
);
