import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/notification_stream_client.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import 'caregiver_repository.dart';

/// Matches reference screen 14-caregiver-alerts-notification-center-fr.png.
class NotificationCenterScreen extends ConsumerStatefulWidget {
  const NotificationCenterScreen({super.key});

  @override
  ConsumerState<NotificationCenterScreen> createState() => _NotificationCenterScreenState();
}

class _NotificationCenterScreenState extends ConsumerState<NotificationCenterScreen> {
  List<NotificationItemModel> _items = <NotificationItemModel>[];
  String _filter = 'ALL';
  bool _loading = true;
  bool _liveConnected = false;
  CancelToken? _sseCancelToken;
  StreamSubscription<LiveNotificationEvent>? _sseSub;

  @override
  void initState() {
    super.initState();
    _load();
    _connectLiveStream();
  }

  @override
  void dispose() {
    _sseCancelToken?.cancel();
    _sseSub?.cancel();
    super.dispose();
  }

  void _connectLiveStream() {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    if (!session.isAuthenticated || session.accessToken == null) return;
    _sseCancelToken = CancelToken();
    _sseSub = ref
        .read(notificationStreamClientProvider)
        .subscribe(session, cancelToken: _sseCancelToken)
        .listen(
      (LiveNotificationEvent event) {
        if (!mounted) return;
        if (event.eventName == 'connected') {
          setState(() => _liveConnected = true);
        } else if (event.eventName == 'notification') {
          unawaited(_load());
          final String title = event.data['title'] as String? ?? 'Alerte';
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('🔔 $title')),
          );
        }
      },
      onDone: () {
        if (mounted) setState(() => _liveConnected = false);
      },
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final List<NotificationItemModel> list =
          await ref.read(caregiverRepositoryProvider).listNotifications(session);
      if (mounted) {
        setState(() {
          _items = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _handleAction(NotificationItemModel n) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final CaregiverRepository repo = ref.read(caregiverRepositoryProvider);
    if (n.referenceId != null && n.type.contains('ABSENCE')) {
      await repo.acknowledgeAlert(session, n.referenceId!);
    } else if (n.referenceId != null && (n.type.contains('SOS') || n.type.contains('HELP'))) {
      await repo.acceptAssistanceRequest(session, n.referenceId!);
    }
    await repo.markRead(session, n.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final List<NotificationItemModel> filtered = _items.where((NotificationItemModel n) {
      if (_filter == 'URGENT') {
        return n.type.contains('SOS') || n.type.contains('ABSENCE') || n.type.contains('MISSED');
      }
      if (_filter == 'HELP') {
        return n.type.contains('HELP') || n.type.contains('ASSISTANCE');
      }
      return true;
    }).toList();

    return Column(
      children: <Widget>[
        Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: AmanPalette.light.brandPrimary,
            borderRadius: const BorderRadiusDirectional.only(
              bottomStart: Radius.circular(28),
              bottomEnd: Radius.circular(28),
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        "Centre d'alertes (${_items.where((NotificationItemModel i) => i.isUnread).length})"
                        "${_liveConnected ? ' • Live ●' : ''}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      IconButton(
                        onPressed: _load,
                        icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      _FilterChip(label: 'Toutes', active: _filter == 'ALL', onTap: () => setState(() => _filter = 'ALL')),
                      _FilterChip(label: 'Urgentes', active: _filter == 'URGENT', onTap: () => setState(() => _filter = 'URGENT')),
                      _FilterChip(label: 'Assistance', active: _filter == 'HELP', onTap: () => setState(() => _filter = 'HELP')),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : filtered.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune alerte — tout est calme ✓',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsetsDirectional.all(16),
                      itemCount: filtered.length,
                      itemBuilder: (BuildContext context, int i) {
                        final NotificationItemModel n = filtered[i];
                        final bool isSos = n.type.contains('SOS');
                        final bool isAbsence = n.type.contains('ABSENCE');
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsetsDirectional.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: <Widget>[
                                Text(
                                  n.title,
                                  style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: isSos
                                        ? AmanPalette.light.urgentSosRed
                                        : AmanPalette.light.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(n.body, style: const TextStyle(fontSize: 16)),
                                const SizedBox(height: 10),
                                if (n.isUnread)
                                  ElevatedButton(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: isSos
                                          ? AmanPalette.light.urgentSosRed
                                          : AmanPalette.light.brandPrimary,
                                      foregroundColor: Colors.white,
                                      minimumSize: const Size.fromHeight(48),
                                    ),
                                    onPressed: () => _handleAction(n),
                                    child: Text(
                                      isAbsence
                                          ? "Je l'appelle"
                                          : (isSos ? "Je m'en occupe" : 'Marquer comme lu'),
                                    ),
                                  )
                                else
                                  Text(
                                    '✓ Lu / traité',
                                    style: TextStyle(
                                      color: AmanPalette.light.checkinSuccess,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.active, required this.onTap});

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          color: active ? AmanPalette.light.brandPrimary : Colors.white,
          fontWeight: FontWeight.w700,
        ),
      ),
      selected: active,
      selectedColor: Colors.white,
      backgroundColor: Colors.white.withValues(alpha: 0.2),
      side: BorderSide.none,
      onSelected: (_) => onTap(),
    );
  }
}
