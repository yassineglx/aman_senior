import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_scaffold.dart';
import 'assistance_repository.dart';
import 'urgent_sos_screen.dart';

/// Matches reference screen 09-senior-contacts-help-request-fr.png.
class HelpRequestScreen extends ConsumerStatefulWidget {
  const HelpRequestScreen({super.key});

  @override
  ConsumerState<HelpRequestScreen> createState() => _HelpRequestScreenState();
}

class _HelpRequestScreenState extends ConsumerState<HelpRequestScreen> {
  List<QuickContactModel> _contacts = <QuickContactModel>[];
  bool _sending = false;
  String? _sentNotice;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) return;
    final List<QuickContactModel> list =
        await ref.read(assistanceRepositoryProvider).fetchContacts(session, seniorId);
    if (mounted) {
      setState(() => _contacts = list);
    }
  }

  Future<void> _sendHelp(String category, String label) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _sentNotice = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    await ref.read(assistanceRepositoryProvider).createHelpRequest(
          session,
          category: category,
          message: label,
        );
    if (!mounted) return;
    setState(() {
      _sending = false;
      _sentNotice = 'Demande "$label" envoyée à vos proches ✓';
    });
  }

  Future<void> _triggerSos() async {
    if (_sending) return;
    setState(() => _sending = true);
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final AssistanceRequestModel sos =
        await ref.read(assistanceRepositoryProvider).triggerSos(session);
    if (!mounted) return;
    setState(() => _sending = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => UrgentSosScreen(
          sosRequest: sos,
          rank1Contact: _contacts.isEmpty ? null : _contacts.first,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';

    return SeniorScaffold(
      title: isAr ? 'أقاربي والمساعدة' : 'Mes proches & Aide',
      subtitle: isAr
          ? 'حركة واحدة للاتصال أو طلب المساعدة'
          : "Un geste pour appeler ou demander de l'aide",
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(16),
        children: <Widget>[
          for (final QuickContactModel c in _contacts) ...<Widget>[
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsetsDirectional.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      c.fullName,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                    ),
                    Text(
                      '${c.relationshipLabel} • Rang ${c.escalationRank}',
                      style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 15),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AmanPalette.light.brandPrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => triggerContactLinkFeedback(
                              context,
                              actionLabel: 'Appel',
                              uri: 'tel:${c.phone}',
                            ),
                            icon: const Icon(Icons.phone_rounded, size: 18),
                            label: Text(isAr ? 'اتصل' : 'Appeler'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AmanPalette.light.checkinSuccess,
                              side: BorderSide(color: AmanPalette.light.checkinSuccess),
                              minimumSize: const Size.fromHeight(48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            ),
                            onPressed: () => triggerContactLinkFeedback(
                              context,
                              actionLabel: 'WhatsApp',
                              uri: c.whatsappUrl,
                            ),
                            icon: const Icon(Icons.chat_rounded, size: 18),
                            label: const Text('WhatsApp'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            isAr ? 'اطلب يد المساعدة:' : 'Demander un coup de main :',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          if (_sentNotice != null) ...<Widget>[
            Container(
              padding: const EdgeInsetsDirectional.all(12),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: AmanPalette.light.checkinSuccess.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AmanPalette.light.checkinSuccess),
              ),
              child: Text(
                _sentNotice!,
                style: TextStyle(
                  color: AmanPalette.light.checkinSuccess,
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.25,
            children: <Widget>[
              _HelpActionTile(
                key: const Key('help_card_CALL_ME'),
                icon: Icons.phone_in_talk_rounded,
                label: isAr ? 'اتصل بي' : 'Appelle-moi',
                onTap: () => _sendHelp('CALL_ME', 'Appelle-moi'),
              ),
              _HelpActionTile(
                key: const Key('help_card_VISIT_ME'),
                icon: Icons.home_rounded,
                label: isAr ? 'تعال عندي' : 'Viens me voir',
                onTap: () => _sendHelp('VISIT_ME', 'Viens me voir'),
              ),
              _HelpActionTile(
                key: const Key('help_card_GROCERIES'),
                icon: Icons.shopping_cart_rounded,
                label: isAr ? 'المقتنيات' : 'Courses',
                onTap: () => _sendHelp('GROCERIES', 'Courses'),
              ),
              _HelpActionTile(
                key: const Key('help_card_OTHER'),
                icon: Icons.chat_bubble_outline_rounded,
                label: isAr ? 'أخرى' : 'Autre',
                onTap: () => _sendHelp('OTHER', 'Autre'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            key: const Key('sos_urgent_button'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AmanPalette.light.urgentSosRed,
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(64),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            ),
            onPressed: _sending ? null : _triggerSos,
            icon: const Icon(Icons.sos_rounded, size: 28),
            label: Text(
              isAr ? 'نداء طوارئ SOS' : 'SOS Urgent',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
            ),
          ),
        ],
      ),
    );
  }
}

class _HelpActionTile extends StatelessWidget {
  const _HelpActionTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 32, color: AmanPalette.light.brandPrimary),
              const SizedBox(height: 8),
              Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
