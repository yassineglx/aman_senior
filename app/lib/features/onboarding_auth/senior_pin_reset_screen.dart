import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/digit_normalizer.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';

class SeniorPinResetScreen extends ConsumerStatefulWidget {
  const SeniorPinResetScreen({super.key, this.initialPhone = '+212600000001'});

  final String initialPhone;

  @override
  ConsumerState<SeniorPinResetScreen> createState() => _SeniorPinResetScreenState();
}

class _SeniorPinResetScreenState extends ConsumerState<SeniorPinResetScreen> {
  late final TextEditingController _phoneCtrl = TextEditingController(text: widget.initialPhone);
  final TextEditingController _pinCtrl = TextEditingController();
  bool _submitting = false;
  String? _statusMsg;
  bool _isError = false;

  @override
  void dispose() {
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final String phone = DigitNormalizer.toAsciiDigits(_phoneCtrl.text.trim());
    final String newPin = DigitNormalizer.toAsciiDigits(_pinCtrl.text.trim());
    if (!RegExp(r'^\d{4,6}$').hasMatch(newPin)) {
      setState(() {
        _isError = true;
        _statusMsg = 'Le nouveau code PIN doit contenir 4 à 6 chiffres.';
      });
      return;
    }
    setState(() {
      _submitting = true;
      _statusMsg = null;
    });
    try {
      await ref.read(sessionAndApiEngineProvider).dio.post<Map<String, dynamic>>(
        '/api/v1/auth/pin-reset/request',
        data: <String, Object?>{'phone': phone, 'newPin': newPin},
      );
      if (mounted) {
        setState(() {
          _isError = false;
          _statusMsg =
              'Demande envoyée ✓ Un proche actif doit confirmer le changement après appel.';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isError = true;
          _statusMsg =
              "Impossible d'envoyer la demande (vérifiez le numéro et qu'un proche est lié).";
        });
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isAr = ref.watch(a11yPreferencesProvider).locale.languageCode == 'ar';
    return SeniorScaffold(
      title: isAr ? 'استعادة الرمز السري' : 'Code PIN oublié',
      subtitle: isAr
          ? 'يحتاج تأكيد أحد أقاربك المرتبطين'
          : 'Validation sécurisée par un proche lié',
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(20),
        children: <Widget>[
          TextField(
            key: const Key('pin_reset_phone_input'),
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: isAr ? 'رقم الهاتف' : 'Numéro de téléphone',
              prefixIcon: const Icon(Icons.phone_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('pin_reset_new_pin_input'),
            controller: _pinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            decoration: InputDecoration(
              labelText: isAr ? 'الرمز السري الجديد (4-6 أرقام)' : 'Nouveau code PIN (4 à 6 chiffres)',
              prefixIcon: const Icon(Icons.pin_rounded),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 16),
          SeniorActionCardButton(
            icon: Icons.send_rounded,
            label: isAr ? 'إرسال طلب التأكيد' : 'Demander la validation',
            isLoading: _submitting,
            onPressed: _submit,
          ),
          if (_statusMsg != null) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsetsDirectional.all(14),
              decoration: BoxDecoration(
                color: (_isError ? AmanPalette.light.urgentSosRed : AmanPalette.light.checkinSuccess)
                    .withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                _statusMsg!,
                style: TextStyle(
                  color: _isError ? AmanPalette.light.urgentSosRed : AmanPalette.light.checkinSuccess,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
