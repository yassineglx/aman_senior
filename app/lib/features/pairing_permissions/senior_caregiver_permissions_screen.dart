import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import '../../design_system/permission_toggle_tile.dart';
import '../../design_system/senior_scaffold.dart';
import 'pairing_repository.dart';

class SeniorCaregiverPermissionsScreen extends ConsumerStatefulWidget {
  const SeniorCaregiverPermissionsScreen({super.key, required this.link});

  final CareLinkModel link;

  @override
  ConsumerState<SeniorCaregiverPermissionsScreen> createState() => _SeniorCaregiverPermissionsScreenState();
}

class _SeniorCaregiverPermissionsScreenState extends ConsumerState<SeniorCaregiverPermissionsScreen> {
  late String _status;
  late CarePermissionsMatrix _perms;
  bool _busy = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _status = widget.link.status;
    _perms = widget.link.permissions;
  }

  Future<void> _confirm(bool accept) async {
    setState(() => _busy = true);
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      final CareLinkModel updated = await ref
          .read(pairingRepositoryProvider)
          .confirmLink(session, widget.link.id, accept: accept);
      setState(() {
        _status = updated.status;
        _perms = updated.permissions;
        _feedback = accept ? 'Lien activé — vous choisissez ce qui est partagé.' : 'Lien refusé.';
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _applyPermissions(CarePermissionsMatrix next) async {
    final CarePermissionsMatrix previous = _perms;
    setState(() {
      _perms = next;
      _feedback = null;
    });
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      final CareLinkModel updated = await ref
          .read(pairingRepositoryProvider)
          .updatePermissions(session, widget.link.id, next);
      setState(() => _perms = updated.permissions);
    } catch (_) {
      setState(() {
        _perms = previous;
        _feedback = 'Impossible de sauvegarder — réessayez.';
      });
    }
  }

  Future<void> _revoke() async {
    final bool confirmed = await BinaryConfirmDialog.show(
      context,
      title: 'Révoquer ${widget.link.caregiverName} ?',
      message: "L'accès et toutes les alertes vers ce proche s'arrêteront immédiatement.",
      yesLabel: 'Oui, révoquer',
      noLabel: 'Non, garder',
    );
    if (!confirmed) return;
    setState(() => _busy = true);
    try {
      final AuthSessionState session = ref.read(authSessionStateProvider);
      await ref.read(pairingRepositoryProvider).revokeLink(session, widget.link.id);
      if (mounted) Navigator.of(context).pop(true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SeniorScaffold(
      title: 'Autorisations — ${widget.link.caregiverName}',
      subtitle: 'Vous gardez le contrôle — tout est désactivé par défaut.',
      showHomeButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            if (_status == 'EN_ATTENTE') ...<Widget>[
              Card(
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        'Accepter de vous lier avec ${widget.link.caregiverName} ?',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AmanPalette.light.checkinSuccess,
                                foregroundColor: Colors.white,
                                minimumSize: const Size.fromHeight(56),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              ),
                              onPressed: _busy ? null : () => _confirm(true),
                              icon: const Icon(Icons.check_rounded),
                              label: const Text('Oui', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size.fromHeight(56),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                              ),
                              onPressed: _busy ? null : () => _confirm(false),
                              icon: const Icon(Icons.close_rounded),
                              label: const Text('Non', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (_feedback != null) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  _feedback!,
                  style: TextStyle(color: AmanPalette.light.brandPrimary, fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
            ],
            Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 8),
                child: Column(
                  children: <Widget>[
                    PermissionToggleTile(
                      icon: Icons.mark_chat_read_outlined,
                      iconBackground: const Color(0xFFE9F5EE),
                      iconColor: AmanPalette.light.checkinSuccess,
                      label: 'Voir mes confirmations « Je vais bien »',
                      value: _perms.canViewCheckins,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(canViewCheckins: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.medication_outlined,
                      iconBackground: const Color(0xFFFEE2E2),
                      iconColor: AmanPalette.light.urgentSosRed,
                      label: 'Voir mes médicaments',
                      value: _perms.canViewMedications,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(canViewMedications: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.calendar_today_outlined,
                      iconBackground: const Color(0xFFEDE9FE),
                      iconColor: const Color(0xFF6D28D9),
                      label: 'Voir mes rendez-vous médicaux',
                      value: _perms.canViewAppointments,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(canViewAppointments: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.notifications_active_outlined,
                      iconBackground: const Color(0xFFFEF3C7),
                      iconColor: AmanPalette.light.warningAmber,
                      label: 'Modifier mes rappels',
                      value: _perms.canEditReminders,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(canEditReminders: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.home_outlined,
                      iconBackground: const Color(0xFFFFEDD5),
                      iconColor: const Color(0xFFC2410C),
                      label: "Alertes d'absence quotidienne",
                      value: _perms.receivesAbsenceAlerts,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(receivesAbsenceAlerts: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.medication_liquid_outlined,
                      iconBackground: const Color(0xFFE0F2FE),
                      iconColor: const Color(0xFF0369A1),
                      label: 'Alertes de prise manquée',
                      helperText: _perms.canViewMedications
                          ? null
                          : 'Activez d’abord « Voir mes médicaments » (RG-1)',
                      value: _perms.receivesMissedDoseAlerts,
                      enabled: !_busy && _perms.canViewMedications,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(receivesMissedDoseAlerts: v)),
                    ),
                    const Divider(height: 1),
                    PermissionToggleTile(
                      icon: Icons.sos_outlined,
                      iconBackground: const Color(0xFFFEE2E2),
                      iconColor: AmanPalette.light.urgentSosRed,
                      label: "Demandes d'aide et SOS",
                      value: _perms.receivesHelpRequests,
                      enabled: !_busy,
                      onChanged: (bool v) => _applyPermissions(_perms.copyWith(receivesHelpRequests: v)),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6F4F2),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Text("Ordre d'escalade : ", style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      DropdownButton<int>(
                        value: _perms.escalationRank,
                        underline: const SizedBox.shrink(),
                        items: <int>[1, 2, 3, 4, 5]
                            .map((int r) => DropdownMenuItem<int>(value: r, child: Text('Rang $r')))
                            .toList(),
                        onChanged: _busy
                            ? null
                            : (int? r) {
                                if (r != null) _applyPermissions(_perms.copyWith(escalationRank: r));
                              },
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AmanPalette.light.urgentSosRed,
                    side: BorderSide(color: AmanPalette.light.urgentSosRed, width: 1.5),
                    minimumSize: const Size(160, 52),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _busy ? null : _revoke,
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Révoquer ce proche', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
