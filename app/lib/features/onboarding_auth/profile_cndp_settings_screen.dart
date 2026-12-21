import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/binary_confirm_dialog.dart';
import '../../design_system/non_medical_disclaimer_card.dart';
import '../../design_system/senior_action_card_button.dart';
import '../../design_system/senior_scaffold.dart';

class ProfileCndpSettingsScreen extends ConsumerStatefulWidget {
  const ProfileCndpSettingsScreen({super.key});

  @override
  ConsumerState<ProfileCndpSettingsScreen> createState() => _ProfileCndpSettingsScreenState();
}

class _ProfileCndpSettingsScreenState extends ConsumerState<ProfileCndpSettingsScreen> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _relationshipCtrl;
  TimeOfDay _checkinDeadline = const TimeOfDay(hour: 11, minute: 0);
  int _checkinGraceMinutes = 30;
  bool _savingProfile = false;
  bool _savingCheckin = false;
  String? _statusMessage;

  @override
  void initState() {
    super.initState();
    final AuthSessionState session = ref.read(authSessionStateProvider);
    _nameCtrl = TextEditingController(text: session.fullName ?? '');
    _relationshipCtrl = TextEditingController();
    unawaited(_loadRemoteSettings());
  }

  Future<void> _loadRemoteSettings() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    if (!session.isAuthenticated || session.accessToken == null) return;
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<Map<String, dynamic>> meRes = await api.dio.get<Map<String, dynamic>>(
        '/api/v1/users/me',
        options: api.authHeaders(session.accessToken),
      );
      final Map<String, dynamic>? me = meRes.data;
      if (mounted && me != null) {
        setState(() {
          if ((me['fullName'] as String?)?.isNotEmpty == true) {
            _nameCtrl.text = me['fullName'] as String;
          }
          if ((me['relationshipLabel'] as String?)?.isNotEmpty == true) {
            _relationshipCtrl.text = me['relationshipLabel'] as String;
          }
        });
      }
    } catch (_) {
      // Offline resilient: keep locally cached values.
    }
    if (session.role == AppUserRole.senior && session.userId != null) {
      try {
        final Response<Map<String, dynamic>> wbRes = await api.dio.get<Map<String, dynamic>>(
          '/api/v1/seniors/${session.userId}/wellbeing-settings',
          options: api.authHeaders(session.accessToken),
        );
        final Map<String, dynamic>? wb = wbRes.data;
        if (mounted && wb != null) {
          final String? deadlineRaw = wb['deadlineTime'] as String?;
          final int? grace = (wb['graceMinutes'] as num?)?.toInt();
          setState(() {
            if (deadlineRaw != null && deadlineRaw.contains(':')) {
              final List<String> parts = deadlineRaw.split(':');
              final int? h = int.tryParse(parts[0]);
              final int? m = int.tryParse(parts[1]);
              if (h != null && m != null) {
                _checkinDeadline = TimeOfDay(hour: h, minute: m);
              }
            }
            if (grace != null && <int>[30, 60, 90].contains(grace)) {
              _checkinGraceMinutes = grace;
            }
          });
        }
      } catch (_) {
        // Offline resilient.
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _relationshipCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final String name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _statusMessage = isAr ? 'الاسم الكامل إجباري.' : 'Le nom complet est obligatoire.');
      return;
    }
    setState(() {
      _savingProfile = true;
      _statusMessage = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    final A11yPreferencesState prefs = ref.read(a11yPreferencesProvider);
    final String localeCode =
        prefs.locale.toString() == 'ar_MA' ? 'ar_MA' : prefs.locale.languageCode;
    try {
      await api.dio.put<Map<String, dynamic>>(
        '/api/v1/users/me',
        data: <String, Object?>{
          'fullName': name,
          if (_relationshipCtrl.text.trim().isNotEmpty)
            'relationshipLabel': _relationshipCtrl.text.trim(),
          'preferredLocale': localeCode,
          'fontScale': prefs.fontScale,
        },
        options: api.authHeaders(session.accessToken),
      );
      final AuthSessionState updated = session.copyWith(fullName: name);
      ref.read(authSessionStateProvider.notifier).state = updated;
      await api.persistSession(updated);
      if (mounted) {
        setState(() => _statusMessage = isAr ? 'تم حفظ الملف الشخصي ✓' : 'Profil mis à jour ✓');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _statusMessage = isAr ? 'تعذر تحديث الملف الشخصي.' : 'Impossible de mettre à jour le profil.');
      }
    } finally {
      if (mounted) setState(() => _savingProfile = false);
    }
  }

  Future<void> _pickDeadline() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _checkinDeadline,
    );
    if (picked != null) {
      setState(() => _checkinDeadline = picked);
    }
  }

  Future<void> _saveCheckinWindow() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    if (session.userId == null) return;
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    setState(() {
      _savingCheckin = true;
      _statusMessage = null;
    });
    final String deadlineStr =
        '${_checkinDeadline.hour.toString().padLeft(2, '0')}:${_checkinDeadline.minute.toString().padLeft(2, '0')}';
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      await api.dio.put<Map<String, dynamic>>(
        '/api/v1/seniors/${session.userId}/wellbeing-settings',
        data: <String, Object?>{
          'seniorId': session.userId,
          'deadlineTime': deadlineStr,
          'graceMinutes': _checkinGraceMinutes,
        },
        options: api.authHeaders(session.accessToken),
      );
      if (mounted) {
        setState(() {
          _statusMessage = isAr
              ? 'تم تحديث وقت التأكيد اليومي ($deadlineStr) ✓'
              : 'Heure de confirmation mise à jour ($deadlineStr) ✓';
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = isAr
              ? 'تعذر حفظ وقت التأكيد اليومي.'
              : 'Impossible de mettre à jour l’horaire de confirmation.';
        });
      }
    } finally {
      if (mounted) setState(() => _savingCheckin = false);
    }
  }

  Future<void> _deleteAccount() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final bool isAr = ref.read(a11yPreferencesProvider).locale.languageCode == 'ar';
    final bool confirm = await BinaryConfirmDialog.show(
      context,
      title: isAr ? 'حذف حسابي نهائياً (CNDP)؟' : 'Supprimer mon compte (CNDP) ?',
      message: isAr
          ? 'سيتم محو بياناتك الشخصية نهائياً وفق القانون 09-08. لا يمكن التراجع عن هذا الإجراء.'
          : 'Vos données personnelles seront anonymisées conformément à la Loi 09-08. Action irréversible.',
      destructive: true,
    );
    if (!confirm || !mounted) return;

    final String? secret = await showDialog<String>(
      context: context,
      builder: (_) => _SecretConfirmDialog(
        isAr: isAr,
        isSenior: session.role == AppUserRole.senior,
      ),
    );
    if (secret == null || secret.isEmpty || !mounted) return;

    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      await api.deleteMyAccount(session, secret);
      ref.read(authSessionStateProvider.notifier).state = const AuthSessionState.unauthenticated();
      if (mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
    } on DioException catch (e) {
      if (mounted) {
        final bool wrongSecret = e.response?.statusCode == 403;
        setState(() {
          _statusMessage = wrongSecret
              ? (isAr
                  ? 'الرمز السري أو كلمة المرور غير صحيحة.'
                  : 'Code PIN / mot de passe incorrect — suppression annulée.')
              : (isAr
                  ? 'تعذر الاتصال بالخادم — لم يتم حذف الحساب.'
                  : 'Erreur réseau ou serveur — suppression non effectuée.');
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _statusMessage = isAr
              ? 'حدث خطأ غير متوقع — لم يتم حذف الحساب.'
              : 'Erreur inattendue — suppression annulée.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final A11yPreferencesState prefs = ref.watch(a11yPreferencesProvider);
    final AuthSessionState session = ref.watch(authSessionStateProvider);
    final bool isAr = prefs.locale.languageCode == 'ar';
    final bool isSenior = session.role == AppUserRole.senior;
    final String deadlineText =
        '${_checkinDeadline.hour.toString().padLeft(2, '0')}:${_checkinDeadline.minute.toString().padLeft(2, '0')}';

    return SeniorScaffold(
      title: isAr ? 'الإعدادات والخصوصية' : 'Paramètres & Confidentialité',
      subtitle: isAr ? 'القانون 09-08 CNDP • سهولة الاستخدام' : 'CNDP Loi 09-08 • Accessibilité',
      showHomeButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsetsDirectional.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            // Language + Theme + Font scale
            Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      isAr ? 'اللغة' : 'Langue de l’application',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        ChoiceChip(
                          key: const Key('settings_locale_fr'),
                          label: const Text('Français'),
                          selected: prefs.locale.toString() == 'fr',
                          onSelected: (_) =>
                              ref.read(a11yPreferencesProvider.notifier).setLocale(const Locale('fr')),
                        ),
                        ChoiceChip(
                          key: const Key('settings_locale_ar'),
                          label: const Text('العربية'),
                          selected: prefs.locale.toString() == 'ar',
                          onSelected: (_) =>
                              ref.read(a11yPreferencesProvider.notifier).setLocale(const Locale('ar')),
                        ),
                        ChoiceChip(
                          key: const Key('settings_locale_ar_MA'),
                          label: const Text('الدارجة'),
                          selected: prefs.locale.toString() == 'ar_MA',
                          onSelected: (_) => ref
                              .read(a11yPreferencesProvider.notifier)
                              .setLocale(const Locale('ar', 'MA')),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'المظهر (WCAG 2.2)' : 'Thème visuel (WCAG 2.2)',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: AmanThemeVariant.values.map((AmanThemeVariant v) {
                        return ChoiceChip(
                          label: Text(switch (v) {
                            AmanThemeVariant.light => isAr ? 'فاتح' : 'Clair',
                            AmanThemeVariant.dark => isAr ? 'داكن' : 'Sombre',
                            AmanThemeVariant.highContrast => isAr ? 'تباين عالي' : 'Contraste élevé',
                          }),
                          selected: prefs.themeVariant == v,
                          onSelected: (_) => ref.read(a11yPreferencesProvider.notifier).setTheme(v),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      '${isAr ? 'حجم الخط' : 'Taille du texte'} : ${(prefs.fontScale * 100).round()}%',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    Slider(
                      value: prefs.fontScale,
                      min: 1.0,
                      max: 2.0,
                      divisions: 10,
                      onChanged: (double v) => ref.read(a11yPreferencesProvider.notifier).setFontScale(v),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            // Profile editor
            Card(
              child: Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      isAr ? 'ملفي الشخصي' : 'Mon profil',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      key: const Key('profile_fullname_field'),
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: isAr ? 'الاسم الكامل' : 'Nom complet',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                    ),
                    if (!isSenior) ...<Widget>[
                      const SizedBox(height: 10),
                      TextField(
                        controller: _relationshipCtrl,
                        decoration: InputDecoration(
                          labelText: isAr ? 'صلة القرابة (مثال : ابن، ابنة)' : 'Lien familial (ex : Fils, Fille)',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AmanPalette.light.brandPrimary,
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _savingProfile ? null : _saveProfile,
                      icon: const Icon(Icons.save_rounded),
                      label: Text(isAr ? 'حفظ الملف الشخصي' : 'Enregistrer mon profil'),
                    ),
                  ],
                ),
              ),
            ),
            if (isSenior) ...<Widget>[
              const SizedBox(height: 14),
              Card(
                key: const Key('senior_checkin_deadline_card'),
                child: Padding(
                  padding: const EdgeInsetsDirectional.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        isAr ? 'وقت التأكيد اليومي (أنا بخير)' : 'Heure de confirmation « Je vais bien »',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        onPressed: _pickDeadline,
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text('${isAr ? 'الموعد الأقصى' : 'Heure limite'} : $deadlineText'),
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: <int>[30, 60, 90].map((int m) {
                          return ChoiceChip(
                            label: Text('+ $m min'),
                            selected: _checkinGraceMinutes == m,
                            onSelected: (_) => setState(() => _checkinGraceMinutes = m),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AmanPalette.light.brandPrimary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        ),
                        onPressed: _savingCheckin ? null : _saveCheckinWindow,
                        child: Text(isAr ? 'حفظ التوقيت اليومي' : 'Enregistrer mon horaire'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _statusMessage!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AmanPalette.light.brandPrimary, fontSize: 15, fontWeight: FontWeight.w700),
              ),
            ],
            const SizedBox(height: 14),
            NonMedicalDisclaimerCard(locale: prefs.locale),
            const SizedBox(height: 14),
            SeniorActionCardButton(
              icon: Icons.download_rounded,
              label: isAr ? 'تصدير بياناتي (CNDP)' : 'Exporter mes données (CNDP)',
              outlined: true,
              onPressed: () async {
                final Map<String, dynamic> data =
                    await ref.read(sessionAndApiEngineProvider).exportMyData(session);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Export prêt (${data['lawReference'] ?? 'CNDP 09-08'})')),
                  );
                }
              },
            ),
            const SizedBox(height: 10),
            SeniorActionCardButton(
              key: const Key('cndp_delete_account_button'),
              icon: Icons.delete_forever_rounded,
              label: isAr ? 'حذف حسابي (CNDP 09-08)' : 'Supprimer mon compte (CNDP)',
              outlined: true,
              foregroundColor: AmanPalette.light.urgentSosRed,
              onPressed: _deleteAccount,
            ),
            const SizedBox(height: 10),
            SeniorActionCardButton(
              icon: Icons.logout_rounded,
              label: isAr ? 'تسجيل الخروج' : 'Se déconnecter',
              outlined: true,
              onPressed: () async {
                final bool ok = await BinaryConfirmDialog.show(
                  context,
                  title: isAr ? 'تسجيل الخروج؟' : 'Se déconnecter ?',
                  message: isAr
                      ? 'تبقى التذكيرات المحلية نشطة على هذا الهاتف.'
                      : 'Vos rappels locaux restent actifs sur cet appareil.',
                  destructive: false,
                );
                if (ok) {
                  await ref.read(sessionAndApiEngineProvider).logout(session);
                  ref.read(authSessionStateProvider.notifier).state =
                      const AuthSessionState.unauthenticated();
                  if (context.mounted) Navigator.of(context).popUntil((Route<dynamic> r) => r.isFirst);
                }
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _SecretConfirmDialog extends StatefulWidget {
  const _SecretConfirmDialog({required this.isAr, required this.isSenior});

  final bool isAr;
  final bool isSenior;

  @override
  State<_SecretConfirmDialog> createState() => _SecretConfirmDialogState();
}

class _SecretConfirmDialogState extends State<_SecretConfirmDialog> {
  final TextEditingController _secretCtrl = TextEditingController();

  @override
  void dispose() {
    _secretCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.isAr ? 'تأكيد الهوية' : 'Confirmez votre identité'),
      content: TextField(
        key: const Key('cndp_delete_secret_field'),
        controller: _secretCtrl,
        keyboardType: widget.isSenior ? TextInputType.number : TextInputType.text,
        obscureText: true,
        decoration: InputDecoration(
          labelText: widget.isSenior
              ? (widget.isAr ? 'رمزك السري PIN' : 'Votre code PIN')
              : (widget.isAr ? 'كلمة المرور' : 'Votre mot de passe'),
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.isAr ? 'إلغاء' : 'Annuler'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: AmanPalette.light.urgentSosRed,
            foregroundColor: Colors.white,
          ),
          onPressed: () => Navigator.of(context).pop(_secretCtrl.text),
          child: Text(widget.isAr ? 'حذف نهائي' : 'Supprimer'),
        ),
      ],
    );
  }
}
