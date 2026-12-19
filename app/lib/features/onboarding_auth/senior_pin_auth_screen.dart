import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/digit_normalizer.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';
import 'senior_pin_reset_screen.dart';
import 'senior_qr_onboard_screen.dart';

class SeniorPinAuthScreen extends ConsumerStatefulWidget {
  const SeniorPinAuthScreen({super.key});

  @override
  ConsumerState<SeniorPinAuthScreen> createState() => _SeniorPinAuthScreenState();
}

class _SeniorPinAuthScreenState extends ConsumerState<SeniorPinAuthScreen> {
  final TextEditingController _phoneController = TextEditingController(text: '+212600000001');
  String _pin = '';
  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  void _pressDigit(String digit) {
    if (_pin.length >= 6) return;
    HapticFeedback.selectionClick();
    setState(() {
      _pin += DigitNormalizer.toAsciiDigits(digit);
      _error = null;
    });
  }

  void _backspace() {
    if (_pin.isEmpty) return;
    setState(() => _pin = _pin.substring(0, _pin.length - 1));
  }

  Future<void> _submit() async {
    if (_pin.length < 4) {
      setState(() => _error = '4 chiffres minimum / 4 أرقام على الأقل');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final SessionAndApiEngine engine = ref.read(sessionAndApiEngineProvider);
      final AuthSessionState session = await engine.login(
        identifier: DigitNormalizer.toAsciiDigits(_phoneController.text),
        secret: DigitNormalizer.toAsciiDigits(_pin),
      );
      ref.read(authSessionStateProvider.notifier).state = session;
      if (mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    } catch (_) {
      setState(() => _error = 'Numéro ou code PIN incorrect');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';

    return SeniorScaffold(
      title: isAr ? 'أدخل رمزك السري' : 'Entrez votre code PIN',
      subtitle: isAr ? 'طمأنينة لعائلتك، بدون مراقبة' : 'Rassurer vos proches, sans surveillance',
      showHomeButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
              decoration: InputDecoration(
                labelText: isAr ? 'رقم الهاتف' : 'Numéro de téléphone',
                prefixIcon: const Icon(Icons.phone_rounded),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(20)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List<Widget>.generate(4, (int idx) {
                final bool filled = idx < _pin.length;
                return Container(
                  margin: const EdgeInsetsDirectional.symmetric(horizontal: 8),
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: filled ? Theme.of(context).colorScheme.primary : Colors.transparent,
                    border: Border.all(color: Theme.of(context).colorScheme.primary, width: 2.5),
                  ),
                );
              }),
            ),
            if (_error != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AmanPalette.light.urgentSosRed, fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 16),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Column(
                children: <List<String>>[
                  <String>['1', '2', '3'],
                  <String>['4', '5', '6'],
                  <String>['7', '8', '9'],
                  <String>['CLR', '0', 'DEL'],
                ].map((List<String> row) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: row.map((String key) {
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 5),
                            child: _PinKey(
                              keyLabel: key,
                              isAr: isAr,
                              onTap: () {
                                if (key == 'CLR') {
                                  setState(() => _pin = '');
                                } else if (key == 'DEL') {
                                  _backspace();
                                } else {
                                  _pressDigit(key);
                                }
                              },
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 10),
            SeniorActionCardButton(
              icon: Icons.login_rounded,
              label: isAr ? 'دخول' : 'Se connecter',
              isLoading: _loading,
              onPressed: _submit,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
              ),
              onPressed: () {
                setState(() {
                  _phoneController.text = '+212600000001';
                  _pin = '1234';
                });
              },
              icon: const Icon(Icons.auto_fix_high_rounded),
              label: Text(
                isAr ? 'تعبئة حساب تجريبي (الحاج أحمد)' : 'Préremplir démo (Hajj Ahmed • 1234)',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              key: const Key('qr_onboard_button'),
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const SeniorQrOnboardScreen()),
                );
              },
              icon: const Icon(Icons.qr_code_2_rounded),
              label: Text(
                isAr ? 'تسجيل جديد برمز القريب (QR)' : "Nouveau Senior ? Code / QR d'un proche",
              ),
            ),
            TextButton.icon(
              key: const Key('forgot_pin_button'),
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SeniorPinResetScreen(initialPhone: _phoneController.text),
                  ),
                );
              },
              icon: const Icon(Icons.help_outline_rounded),
              label: Text(isAr ? 'نسيت الرمز السري؟' : 'Code PIN oublié ?'),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinKey extends StatelessWidget {
  const _PinKey({required this.keyLabel, required this.isAr, required this.onTap});

  final String keyLabel;
  final bool isAr;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Widget child = switch (keyLabel) {
      'DEL' => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            const Icon(Icons.backspace_outlined, size: 22),
            const SizedBox(width: 4),
            Flexible(
              child: Text(isAr ? 'مسح' : 'Eff.', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      'CLR' => const Icon(Icons.lock_reset_rounded, size: 26),
      _ => Text(keyLabel, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
    };

    return SizedBox(
      height: 64,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: Theme.of(context).colorScheme.surface,
          foregroundColor: Theme.of(context).colorScheme.onSurface,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: BorderSide(color: AmanPalette.light.borderSubtle),
          ),
        ),
        onPressed: onTap,
        child: child,
      ),
    );
  }
}
