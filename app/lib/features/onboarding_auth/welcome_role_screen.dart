import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/non_medical_disclaimer_card.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';
import 'caregiver_auth_screen.dart';
import 'senior_pin_auth_screen.dart';

class WelcomeRoleScreen extends ConsumerStatefulWidget {
  const WelcomeRoleScreen({super.key});

  @override
  ConsumerState<WelcomeRoleScreen> createState() => _WelcomeRoleScreenState();
}

class _WelcomeRoleScreenState extends ConsumerState<WelcomeRoleScreen> {
  bool _isSenior = true;
  bool _cndpAccepted = false;

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final bool isDarija = locale.toString() == 'ar_MA';

    final String tagline = isDarija
        ? 'طمأنينة لعائلتك بلا مراقبة.'
        : isAr
            ? 'طمأنينة لعائلتك، بدون مراقبة.'
            : 'Rassurer vos proches, sans surveillance.';

    return SeniorScaffold(
      title: isAr ? 'مرحباً بكم في أمان سينيور' : 'Choisissez votre profil',
      subtitle: tagline,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SeniorActionCardButton(
              icon: Icons.elderly_rounded,
              label: isAr ? 'أنا من كبار السن' : 'Je suis Senior',
              subtitle: isAr ? 'واجهة بسيطة وأزرار كبيرة' : 'Interface simple et grands boutons',
              backgroundColor: AmanPalette.light.surfaceCard,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              selected: _isSenior,
              onPressed: () => setState(() => _isSenior = true),
            ),
            const SizedBox(height: 12),
            SeniorActionCardButton(
              icon: Icons.family_restroom_rounded,
              label: isAr ? 'أنا قريب مساعد' : 'Je suis Proche Aidant',
              subtitle: isAr ? 'متابعة مطمئنة عن بعد' : 'Suivi bienveillant à distance',
              backgroundColor: AmanPalette.light.surfaceCard,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
              selected: !_isSenior,
              onPressed: () => setState(() => _isSenior = false),
            ),
            const SizedBox(height: 16),
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () => setState(() => _cndpAccepted = !_cndpAccepted),
              child: Container(
                constraints: const BoxConstraints(minHeight: 60),
                padding: const EdgeInsetsDirectional.all(14),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: _cndpAccepted ? Theme.of(context).colorScheme.primary : AmanPalette.light.borderSubtle,
                    width: _cndpAccepted ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Checkbox(
                      value: _cndpAccepted,
                      onChanged: (bool? v) => setState(() => _cndpAccepted = v ?? false),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isAr
                            ? 'أوافق على حماية البيانات (القانون 09-08 CNDP): بياناتي تبقى خاصة وتحت سيطرتي.'
                            : 'Protection des données (Loi CNDP 09-08) : vos informations restent privées et sous votre contrôle.',
                        style: const TextStyle(fontSize: 16, height: 1.35),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            NonMedicalDisclaimerCard(locale: locale),
            const SizedBox(height: 20),
            SeniorActionCardButton(
              icon: Icons.check_rounded,
              label: isAr ? 'قبول والمتابعة' : 'Accepter et continuer',
              onPressed: !_cndpAccepted
                  ? null
                  : () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _isSenior
                              ? const SeniorPinAuthScreen()
                              : const CaregiverAuthScreen(),
                        ),
                      );
                    },
            ),
          ],
        ),
      ),
    );
  }
}
