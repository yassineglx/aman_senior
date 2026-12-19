import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import 'assistance_repository.dart';
import 'help_request_screen.dart';

/// Isolated Senior Home Slot for FE-05 (Quick visual contacts).
class QuickContactsSlotCard extends ConsumerStatefulWidget {
  const QuickContactsSlotCard({super.key});

  @override
  ConsumerState<QuickContactsSlotCard> createState() => _QuickContactsSlotCardState();
}

class _QuickContactsSlotCardState extends ConsumerState<QuickContactsSlotCard> {
  List<QuickContactModel> _contacts = <QuickContactModel>[];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null || !session.isAuthenticated) return;
    final List<QuickContactModel> contacts =
        await ref.read(assistanceRepositoryProvider).fetchContacts(session, seniorId);
    if (mounted) {
      setState(() => _contacts = contacts);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final List<QuickContactModel> topTwo = _contacts.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: <Widget>[
            Text(
              isAr ? 'اتصل بقريب' : 'Appeler un proche',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            TextButton(
              style: TextButton.styleFrom(
                minimumSize: const Size(64, 48),
                tapTargetSize: MaterialTapTargetSize.padded,
              ),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const HelpRequestScreen()),
                );
              },
              child: Text(isAr ? 'الكل' : 'Voir tout'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        if (topTwo.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              minTileHeight: 64,
              leading: Icon(Icons.group_rounded, color: AmanPalette.light.brandPrimary),
              title: Text(
                isAr ? 'أضف أقاربك للاتصال السريع' : 'Aucun proche lié pour le moment',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const HelpRequestScreen()),
                );
              },
            ),
          )
        else
          Row(
            children: <Widget>[
              for (int i = 0; i < topTwo.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: _MiniContactCard(contact: topTwo[i]),
                ),
              ],
            ],
          ),
      ],
    );
  }
}

class _MiniContactCard extends StatelessWidget {
  const _MiniContactCard({required this.contact});

  final QuickContactModel contact;

  @override
  Widget build(BuildContext context) {
    final String firstName = contact.fullName.split(' ').first;
    final String initial = firstName.isEmpty ? '?' : firstName.characters.first.toUpperCase();
    return Card(
      margin: EdgeInsets.zero,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () => triggerContactLinkFeedback(
          context,
          actionLabel: 'Appel $firstName',
          uri: 'tel:${contact.phone}',
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              CircleAvatar(
                radius: 24,
                backgroundColor: AmanPalette.light.brandPrimary.withValues(alpha: 0.14),
                child: Text(
                  initial,
                  style: TextStyle(
                    color: AmanPalette.light.brandPrimary,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.phone_outlined, size: 18, color: AmanPalette.light.brandPrimary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      firstName,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
