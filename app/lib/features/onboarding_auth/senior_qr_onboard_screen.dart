import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/digit_normalizer.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/non_medical_disclaimer_card.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';

/// 4-Step QR / 8-char code assisted senior onboarding (RF-1.1 Section 11, screen 02).
class SeniorQrOnboardScreen extends ConsumerStatefulWidget {
  const SeniorQrOnboardScreen({super.key});

  @override
  ConsumerState<SeniorQrOnboardScreen> createState() => _SeniorQrOnboardScreenState();
}

class _SeniorQrOnboardScreenState extends ConsumerState<SeniorQrOnboardScreen> {
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _phoneCtrl = TextEditingController();
  final TextEditingController _pinCtrl = TextEditingController();
  String? _inviterName;
  bool _consentAccepted = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _pinCtrl.dispose();
    super.dispose();
  }

  Future<void> _previewCode() async {
    final String code = _codeCtrl.text.trim().toUpperCase().replaceAll('-', '');
    if (code.length < 6) {
      setState(() => _error = 'Saisissez le code à 8 caractères fourni par votre proche.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<Map<String, dynamic>> res = await api.dio.get<Map<String, dynamic>>(
        '/api/v1/invitations/preview',
        queryParameters: <String, Object?>{'code': code},
      );
      final Map<String, dynamic> data = res.data ?? <String, dynamic>{};
      final Map<String, dynamic>? prefill =
          (data['prefillSenior'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>();
      if (mounted) {
        setState(() {
          _inviterName = data['inviterName'] as String? ?? 'Votre proche';
          if (prefill != null) {
            if ((prefill['fullName'] as String?)?.isNotEmpty == true) {
              _nameCtrl.text = prefill['fullName'] as String;
            }
            if ((prefill['phone'] as String?)?.isNotEmpty == true) {
              _phoneCtrl.text = prefill['phone'] as String;
            }
          }
          _busy = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = 'Code invalide ou expiré.';
        });
      }
    }
  }

  Future<void> _completeOnboarding() async {
    final String code = _codeCtrl.text.trim().toUpperCase().replaceAll('-', '');
    final String phone = DigitNormalizer.toAsciiDigits(_phoneCtrl.text.trim());
    final String pin = DigitNormalizer.toAsciiDigits(_pinCtrl.text.trim());
    if (_nameCtrl.text.trim().isEmpty || phone.isEmpty || !RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      setState(() => _error = 'Vérifiez votre nom, téléphone et code PIN (4 à 6 chiffres).');
      return;
    }
    if (!_consentAccepted) {
      setState(() => _error = 'Veuillez accepter la notice CNDP & non-urgence.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    final Locale locale = ref.read(a11yPreferencesProvider).locale;
    try {
      final Response<Map<String, dynamic>> res = await api.dio.post<Map<String, dynamic>>(
        '/api/v1/auth/onboard-via-qr',
        data: <String, Object?>{
          'code': code,
          'fullName': _nameCtrl.text.trim(),
          'phone': phone,
          'preferredLocale': locale.toString() == 'ar_MA' ? 'ar_MA' : locale.languageCode,
          'pin': pin,
          'cndpConsentAccepted': true,
          'disclaimerAccepted': true,
        },
      );
      final Map<String, dynamic> body = res.data!;
      final Map<String, dynamic> user =
          (body['user'] as Map<dynamic, dynamic>).cast<String, dynamic>();
      ref.read(authSessionStateProvider.notifier).state = AuthSessionState(
        isAuthenticated: true,
        userId: user['id'] as String?,
        fullName: user['fullName'] as String?,
        phone: user['phone'] as String?,
        role: AppUserRole.senior,
        disclaimerAccepted: true,
        accessToken: body['accessToken'] as String?,
        refreshToken: body['refreshToken'] as String?,
      );
      if (mounted) {
        Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = "Impossible de finaliser l'inscription (code déjà utilisé ou numéro existant).";
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';

    return SeniorScaffold(
      title: isAr ? 'التسجيل برمز القريب' : "Inscription avec l'aide d'un proche",
      subtitle: isAr ? '4 خطوات بسيطة وآمنة' : '4 étapes simples — toutes les permissions restent sous votre contrôle',
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(20),
        children: <Widget>[
          TextField(
            controller: _codeCtrl,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: isAr ? '1. رمز الدعوة (8 حروف)' : '1. Code QR / invitation (8 caractères)',
              suffixIcon: IconButton(
                tooltip: 'Vérifier le code',
                onPressed: _busy ? null : _previewCode,
                icon: const Icon(Icons.qr_code_scanner_rounded),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          if (_inviterName != null) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsetsDirectional.all(12),
              decoration: BoxDecoration(
                color: AmanPalette.light.checkinSuccess.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Text(
                'Invitation vérifiée de : $_inviterName ✓',
                style: TextStyle(color: AmanPalette.light.checkinSuccess, fontWeight: FontWeight.w800),
              ),
            ),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _nameCtrl,
            decoration: InputDecoration(
              labelText: isAr ? '2. الاسم الكامل' : '2. Votre nom complet',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _phoneCtrl,
            keyboardType: TextInputType.phone,
            decoration: InputDecoration(
              labelText: isAr ? 'رقم الهاتف' : 'Votre numéro de téléphone (+212...)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _pinCtrl,
            keyboardType: TextInputType.number,
            obscureText: true,
            decoration: InputDecoration(
              labelText: isAr ? '3. اختر رمزاً سرياً (4-6 أرقام)' : '3. Choisissez votre code PIN (4 à 6 chiffres)',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 12),
          CheckboxListTile(
            value: _consentAccepted,
            onChanged: (bool? v) => setState(() => _consentAccepted = v ?? false),
            title: Text(
              isAr
                  ? '4. أوافق على القانون 09-08 CNDP والتنبيه غير الطبي'
                  : '4. J’accepte la protection CNDP (Loi 09-08) et la notice non-médicale',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 8),
          NonMedicalDisclaimerCard(locale: locale),
          if (_error != null) ...<Widget>[
            const SizedBox(height: 10),
            Text(
              _error!,
              style: TextStyle(color: AmanPalette.light.urgentSosRed, fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 16),
          SeniorActionCardButton(
            icon: Icons.verified_user_rounded,
            label: isAr ? 'تأكيد وإنشاء حسابي' : 'Créer mon compte et lier ce proche',
            isLoading: _busy,
            onPressed: _completeOnboarding,
          ),
        ],
      ),
    );
  }
}
