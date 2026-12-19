import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/non_medical_disclaimer_card.dart';
import '../../design_system/senior_scaffold.dart';
import 'assistance_repository.dart';

/// Matches reference screen 10-senior-sos-urgent-fr.png.
class UrgentSosScreen extends ConsumerStatefulWidget {
  const UrgentSosScreen({
    super.key,
    required this.sosRequest,
    this.rank1Contact,
  });

  final AssistanceRequestModel sosRequest;
  final QuickContactModel? rank1Contact;

  @override
  ConsumerState<UrgentSosScreen> createState() => _UrgentSosScreenState();
}

class _UrgentSosScreenState extends ConsumerState<UrgentSosScreen> {
  late AssistanceRequestModel _request;
  bool _canceling = false;

  @override
  void initState() {
    super.initState();
    _request = widget.sosRequest;
  }

  Future<void> _cancelSos() async {
    setState(() => _canceling = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    try {
      final AssistanceRequestModel updated = await ref
          .read(assistanceRepositoryProvider)
          .updateStatus(session, _request.id, 'ANNULEE');
      if (mounted) {
        setState(() {
          _request = updated;
          _canceling = false;
        });
        Navigator.of(context).maybePop();
      }
    } catch (_) {
      if (mounted) {
        setState(() => _canceling = false);
        Navigator.of(context).maybePop();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    final QuickContactModel? contact = widget.rank1Contact;
    final bool accepted = _request.status == 'ACCEPTEE';

    return SeniorScaffold(
      title: isAr ? 'تم إرسال SOS' : 'SOS envoyé',
      subtitle: isAr
          ? 'تم تنبيه جميع أقاربك المختارين'
          : 'Tous vos proches choisis sont alertés',
      headerColor: AmanPalette.light.urgentSosRed,
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: <Widget>[
          Container(
            padding: const EdgeInsetsDirectional.all(18),
            decoration: BoxDecoration(
              color: AmanPalette.light.checkinSuccess.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AmanPalette.light.checkinSuccess, width: 1.5),
            ),
            child: Column(
              children: <Widget>[
                Text(
                  accepted
                      ? "✓ ${_request.acceptedByName ?? 'Un proche'} s'en occupe"
                      : (isAr
                          ? 'تم إرسال التنبيه إلى أقاربك'
                          : 'Alerte envoyée — en attente de prise en charge'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AmanPalette.light.checkinSuccess,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  accepted
                      ? 'Les autres proches ont été informés.'
                      : 'Notification prioritaire envoyée à tous vos proches autorisés.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (contact != null) ...<Widget>[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AmanPalette.light.brandPrimary,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () => triggerContactLinkFeedback(
                context,
                actionLabel: 'Appel ${contact.fullName}',
                uri: 'tel:${contact.phone}',
              ),
              icon: const Icon(Icons.phone_rounded, size: 24),
              label: Text(
                'Appeler ${contact.fullName.split(' ').first} (Rang ${contact.escalationRank})',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: AmanPalette.light.checkinSuccess,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(56),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () => triggerContactLinkFeedback(
                context,
                actionLabel: 'WhatsApp',
                uri: contact.whatsappUrl,
              ),
              icon: const Icon(Icons.chat_rounded, size: 22),
              label: Text(
                'WhatsApp ${contact.fullName.split(' ').first}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 16),
          ],
          const NonMedicalDisclaimerCard(),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            key: const Key('sos_cancel_button'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AmanPalette.light.urgentSosRed,
              side: BorderSide(color: AmanPalette.light.urgentSosRed, width: 1.8),
              minimumSize: const Size.fromHeight(58),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
            onPressed: _canceling ? null : _cancelSos,
            icon: const Icon(Icons.close_rounded),
            label: Text(
              isAr ? 'إلغاء الطلب' : 'Annuler la demande',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}
