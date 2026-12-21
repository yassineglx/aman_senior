import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/alarms/casablanca_schedule_calculator.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_scaffold.dart';
import '../assistance_sos/help_request_screen.dart';
import '../daily_checkin/checkin_repository.dart';
import '../medications_doses/schedule_repository.dart';

/// Matches reference screen 11-senior-voice-assistant-sheet-ar.png (zero cloud API keys).
class SeniorVoiceSheet extends ConsumerStatefulWidget {
  const SeniorVoiceSheet({super.key});

  @override
  ConsumerState<SeniorVoiceSheet> createState() => _SeniorVoiceSheetState();
}

class _SeniorVoiceSheetState extends ConsumerState<SeniorVoiceSheet> {
  final TextEditingController _inputController = TextEditingController();
  String _heardText = '';
  String _replyText = '';
  SeniorVoiceIntent? _lastIntent;
  bool _listening = false;
  String? _micNotice;
  late final VoiceAndA11yEngine _voiceEngine;

  @override
  void initState() {
    super.initState();
    _voiceEngine = ref.read(voiceA11yEngineProvider);
  }

  @override
  void dispose() {
    if (_listening) {
      unawaited(_voiceEngine.stopListening());
    }
    _inputController.dispose();
    super.dispose();
  }

  Future<void> _toggleLiveListening(String fallbackPrompt) async {
    final VoiceAndA11yEngine engine = ref.read(voiceA11yEngineProvider);
    final Locale locale = ref.read(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    if (_listening) {
      await engine.stopListening();
      if (mounted) setState(() => _listening = false);
      return;
    }
    setState(() {
      _listening = true;
      _micNotice = null;
    });
    final bool started = await engine.startListening(
      locale: locale,
      onResult: (String words, bool isFinal) {
        if (!mounted) return;
        setState(() {
          _inputController.text = words;
          _heardText = words;
        });
        if (isFinal && words.trim().isNotEmpty) {
          setState(() => _listening = false);
          _processUtterance(words);
        }
      },
    );
    if (!started && mounted) {
      setState(() {
        _listening = false;
        _micNotice = isAr
            ? 'الميكروفون غير متاح هنا — جرّب العبارات السريعة أو اكتب طلبك.'
            : 'Micro indisponible ici — utilisez les boutons rapides ou saisissez votre phrase.';
      });
      if (_inputController.text.trim().isNotEmpty) {
        await _processUtterance(_inputController.text);
      } else {
        await _processUtterance(fallbackPrompt);
      }
    }
  }

  Future<void> _processUtterance(String utterance) async {
    final String text = utterance.trim();
    if (text.isEmpty) return;
    final VoiceAndA11yEngine engine = ref.read(voiceA11yEngineProvider);
    final Locale locale = ref.read(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final SeniorVoiceIntent intent = engine.parseUtterance(text);

    String reply;
    switch (intent.type) {
      case SeniorVoiceIntentType.nextMedication:
        final AuthSessionState session = ref.read(authSessionStateProvider);
        MedicationModel? nextMed;
        String? nextTime;
        bool fetchFailed = false;
        if (session.userId != null) {
          try {
            final ScheduleSnapshot snap = await ref
                .read(scheduleRepositoryProvider)
                .fetchSnapshot(session, session.userId!);
            final Map<String, MedicationModel> medById = <String, MedicationModel>{
              for (final MedicationModel m in snap.medications) m.id: m,
            };
            final List<DoseEventModel> upcoming = snap.doses
                .where((DoseEventModel d) =>
                    medById.containsKey(d.medicationId) &&
                    (d.status == 'PLANIFIEE' || d.status == 'NOTIFIEE' || d.status == 'REPORTEE'))
                .toList()
              ..sort((DoseEventModel a, DoseEventModel b) => a.scheduledAtUtc.compareTo(b.scheduledAtUtc));
            if (upcoming.isNotEmpty) {
              final DoseEventModel nextDose = upcoming.first;
              nextMed = medById[nextDose.medicationId];
              final local = CasablancaScheduleCalculator.toLocalWallClock(nextDose.scheduledAtUtc);
              nextTime =
                  '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
            } else if (snap.medications.isNotEmpty) {
              nextMed = snap.medications.first;
              nextTime = nextMed.timesOfDay.firstOrNull ?? '08:00';
            }
          } catch (_) {
            fetchFailed = true;
          }
        }
        if (fetchFailed) {
          reply = isAr
              ? 'تعذر الوصول إلى برنامج الأدوية حالياً (وضع غير متصل).'
              : 'Impossible de consulter votre planning hors-ligne pour le moment.';
        } else if (nextMed != null) {
          final String timeLabel = nextTime ?? nextMed.timesOfDay.firstOrNull ?? '08:00';
          final String note = (nextMed.optionalNote != null && nextMed.optionalNote!.isNotEmpty)
              ? ' — ${nextMed.optionalNote}'
              : '';
          reply = isAr
              ? 'الدواء القادم: ${nextMed.name} مع $timeLabel$note'
              : 'Prochain médicament : ${nextMed.name} à $timeLabel$note';
        } else {
          reply = isAr
              ? 'لا يوجد أي دواء مبرمج حالياً.'
              : 'Aucun médicament planifié pour le moment.';
        }
      case SeniorVoiceIntentType.confirmCheckin:
        final AuthSessionState session = ref.read(authSessionStateProvider);
        if (session.userId != null) {
          final DailyCheckinModel c = await ref
              .read(checkinRepositoryProvider)
              .confirmToday(session, session.userId!, source: 'VOICE');
          ref.read(todayCheckinStateProvider.notifier).state = c;
        }
        reply = isAr
            ? 'تم تأكيد أنك بخير وطمأنة أقاربك.'
            : "C'est confirmé : vos proches sont rassurés.";
      case SeniorVoiceIntentType.openHelp:
        reply = isAr
            ? 'سأفتح شاشة طلب المساعدة الآن.'
            : "J'ouvre l'écran de demande d'aide.";
        if (mounted) {
          await Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const HelpRequestScreen()),
          );
        }
      case SeniorVoiceIntentType.callContact:
        final String target = intent.contactQuery ?? (isAr ? 'قريبك' : 'votre proche');
        reply = isAr
            ? 'تأكيد الاتصال بـ $target متاح في شاشة الأقارب.'
            : 'Confirmation d’appel vers $target prête dans Mes proches.';
      case SeniorVoiceIntentType.unknown:
        reply = isAr
            ? 'لم أفهم الطلب. جرّب: شنو هو الدوا الجاي ديالي؟'
            : "Commande non reconnue. Essayez : « Quel est mon prochain médicament ? »";
    }

    if (!mounted) return;
    setState(() {
      _heardText = text;
      _replyText = reply;
      _lastIntent = intent;
      _inputController.text = text;
    });
    unawaited(engine.speakReminder(reply, locale: locale));
  }

  @override
  Widget build(BuildContext context) {
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final List<String> quickPrompts = isAr
        ? <String>[
            'شنو هو الدوا الجاي ديالي؟',
            'أنا بيخير الحمد لله',
            'عيط لـ يوسف',
            'عاونوني',
          ]
        : <String>[
            'Quel est mon prochain médicament ?',
            'Je vais bien',
            'Appelle Youssef',
            "J'ai besoin d'aide",
          ];

    return SeniorScaffold(
      title: isAr ? 'المساعد الصوتي' : 'Assistant vocal',
      subtitle: isAr
          ? 'بدون أنترنت — بالدارجة والعربية والفرنسية'
          : 'Hors-ligne — FR, Arabe & Darija',
      showHomeButton: true,
      body: ListView(
        padding: const EdgeInsetsDirectional.all(20),
        children: <Widget>[
          Center(
            child: InkWell(
              key: const Key('voice_mic_circle'),
              borderRadius: BorderRadius.circular(999),
              onTap: () => _toggleLiveListening(
                _inputController.text.isEmpty ? quickPrompts.first : _inputController.text,
              ),
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _listening ? AmanPalette.light.urgentSosRed : AmanPalette.light.brandPrimary,
                  border: Border.all(
                    color: (_listening ? AmanPalette.light.urgentSosRed : AmanPalette.light.brandPrimary)
                        .withValues(alpha: 0.25),
                    width: 12,
                  ),
                ),
                child: Icon(_listening ? Icons.stop_rounded : Icons.mic_rounded, color: Colors.white, size: 52),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            _listening
                ? (isAr ? 'جاري الاستماع...' : 'Écoute en cours...')
                : (isAr ? 'كنسمع ليك...' : 'Je vous écoute...'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800),
          ),
          if (_micNotice != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              _micNotice!,
              textAlign: TextAlign.center,
              style: TextStyle(color: AmanPalette.light.warningAmber, fontSize: 14, fontWeight: FontWeight.w600),
            ),
          ],
          const SizedBox(height: 14),
          TextField(
            key: const Key('voice_utterance_input'),
            controller: _inputController,
            textInputAction: TextInputAction.send,
            onSubmitted: _processUtterance,
            decoration: InputDecoration(
              labelText: isAr ? 'أو اكتب جملتك' : 'Ou saisissez une phrase vocale',
              suffixIcon: IconButton(
                icon: const Icon(Icons.send_rounded),
                onPressed: () => _processUtterance(_inputController.text),
              ),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: quickPrompts.map((String prompt) {
              return ActionChip(
                label: Text(prompt, style: const TextStyle(fontWeight: FontWeight.w700)),
                onPressed: () => _processUtterance(prompt),
              );
            }).toList(),
          ),
          if (_heardText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 16),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsetsDirectional.all(16),
                child: Column(
                  children: <Widget>[
                    Text(
                      isAr ? 'الطلب المسموع' : 'Commande comprise',
                      style: TextStyle(color: AmanPalette.light.textSecondary, fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '« $_heardText »',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
            ),
          ],
          if (_replyText.isNotEmpty) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsetsDirectional.all(16),
              decoration: BoxDecoration(
                color: AmanPalette.light.checkinSuccess.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AmanPalette.light.checkinSuccess, width: 1.5),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    isAr ? 'الجواب الصوتي' : 'Réponse vocale',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AmanPalette.light.checkinSuccess, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _replyText,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 10),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AmanPalette.light.checkinSuccess,
                      foregroundColor: Colors.white,
                      minimumSize: const Size.fromHeight(50),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => ref
                        .read(voiceA11yEngineProvider)
                        .speakReminder(_replyText, locale: locale),
                    icon: const Icon(Icons.volume_up_rounded),
                    label: Text(
                      isAr
                          ? 'إعادة الاستماع'
                          : (_lastIntent?.type == SeniorVoiceIntentType.unknown ? 'Réécouter' : 'Écouter encore'),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
