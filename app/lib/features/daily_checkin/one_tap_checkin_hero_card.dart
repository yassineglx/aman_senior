import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import 'checkin_calendar_screen.dart';
import 'checkin_repository.dart';

/// Isolated Senior Home Slot for FE-04 (Snug-style 1-tap check-in + 10s non-blocking Undo).
class OneTapCheckinHeroCard extends ConsumerStatefulWidget {
  const OneTapCheckinHeroCard({super.key, this.undoDurationSeconds = 10});

  final int undoDurationSeconds;

  @override
  ConsumerState<OneTapCheckinHeroCard> createState() => _OneTapCheckinHeroCardState();
}

class _OneTapCheckinHeroCardState extends ConsumerState<OneTapCheckinHeroCard> {
  Timer? _undoTimer;
  int _undoSecondsLeft = 0;
  bool _busy = false;
  String? _feedback;

  @override
  void initState() {
    super.initState();
    _syncTodayFromServer();
  }

  @override
  void dispose() {
    _undoTimer?.cancel();
    super.dispose();
  }

  Future<void> _syncTodayFromServer() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null || !session.isAuthenticated) return;
    try {
      final List<DailyCheckinModel> history =
          await ref.read(checkinRepositoryProvider).fetchHistory(session, seniorId);
      if (!mounted) return;
      final DateTime now = DateTime.now();
      final String today =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      DailyCheckinModel? match;
      for (final DailyCheckinModel item in history) {
        if (item.localDate == today) {
          match = item;
          break;
        }
      }
      if (match != null) {
        ref.read(todayCheckinStateProvider.notifier).state = match;
      }
    } catch (_) {
      // Offline-safe: card remains ready for immediate 1-tap check-in.
    }
  }

  Future<void> _confirmInOneTap() async {
    if (_busy) return;
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) return;

    setState(() {
      _busy = true;
      _feedback = null;
    });
    unawaited(HapticFeedback.mediumImpact());

    final DailyCheckinModel confirmed =
        await ref.read(checkinRepositoryProvider).confirmToday(session, seniorId);
    if (!mounted) return;
    ref.read(todayCheckinStateProvider.notifier).state = confirmed;
    setState(() {
      _busy = false;
      _undoSecondsLeft = widget.undoDurationSeconds;
    });
    _startUndoCountdown();
  }

  void _startUndoCountdown() {
    _undoTimer?.cancel();
    _undoTimer = Timer.periodic(const Duration(seconds: 1), (Timer timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      if (_undoSecondsLeft <= 1) {
        timer.cancel();
        setState(() => _undoSecondsLeft = 0);
      } else {
        setState(() => _undoSecondsLeft -= 1);
      }
    });
  }

  Future<void> _undo() async {
    if (_busy) return;
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) return;

    setState(() => _busy = true);
    _undoTimer?.cancel();
    final bool undone = await ref.read(checkinRepositoryProvider).undoToday(session, seniorId);
    if (!mounted) return;
    if (undone) {
      ref.read(todayCheckinStateProvider.notifier).state = null;
      setState(() {
        _busy = false;
        _undoSecondsLeft = 0;
        _feedback = 'Confirmation annulée';
      });
    } else {
      setState(() {
        _busy = false;
        _undoSecondsLeft = 0;
        _feedback = "Délai d'annulation expiré.";
      });
    }
  }

  String _formatClock(DateTime utc) {
    final DateTime local = utc.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final DailyCheckinModel? today = ref.watch(todayCheckinStateProvider);
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AmanPalette p = isDark ? AmanPalette.dark : AmanPalette.light;

    if (today == null) {
      return Semantics(
        button: true,
        label: isAr ? 'أنا بخير' : 'Je vais bien',
        child: Material(
          color: p.checkinSuccess,
          borderRadius: BorderRadius.circular(24),
          elevation: 1,
          child: InkWell(
            key: const Key('one_tap_checkin_button'),
            borderRadius: BorderRadius.circular(24),
            onTap: _busy ? null : _confirmInOneTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 92),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 20, vertical: 18),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      if (_busy)
                        const SizedBox(
                          width: 28,
                          height: 28,
                          child: CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                        )
                      else
                        const Icon(Icons.favorite_rounded, color: Colors.white, size: 30),
                      const SizedBox(width: 10),
                      Flexible(
                        child: Text(
                          isAr ? 'أنا بخير' : 'Je vais bien',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    isAr
                        ? 'اضغط مرة واحدة لطمأنة أقاربك'
                        : 'Appuyez une fois pour rassurer vos proches',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.94),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (_feedback != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      _feedback!,
                      style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: p.checkinSuccess.withValues(alpha: isDark ? 0.2 : 0.1),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: p.checkinSuccess, width: 1.5),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const CheckinCalendarScreen(),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Icon(Icons.check_circle_rounded, color: p.checkinSuccess, size: 30),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      isAr ? 'تم التأكيد — شكراً!' : "C'est confirmé — Merci !",
                      style: TextStyle(
                        color: p.checkinSuccess,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                isAr
                    ? 'تمت طمأنة أقاربك (${_formatClock(today.confirmedAtUtc)})'
                    : 'Vos proches choisis sont rassurés (${_formatClock(today.confirmedAtUtc)})'
                        '${today.pendingSync ? ' • hors-ligne' : ''}',
                textAlign: TextAlign.center,
                style: TextStyle(color: p.textSecondary, fontSize: 15),
              ),
              if (_undoSecondsLeft > 0) ...<Widget>[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  key: const Key('checkin_undo_pill'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: p.warningAmber,
                    backgroundColor: p.surfaceCard,
                    side: BorderSide(color: p.warningAmber, width: 1.8),
                    minimumSize: const Size.fromHeight(56),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                  ),
                  onPressed: _busy ? null : _undo,
                  icon: const Icon(Icons.undo_rounded, size: 22),
                  label: Text(
                    isAr
                        ? 'تراجع ($_undoSecondsLeft ث)'
                        : 'Annuler (${_undoSecondsLeft}s)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final (String moodKey, String emoji, String labelFr, String labelAr) in <(String, String, String, String)>[
                    ('GOOD', '😊', 'Bien', 'بخير'),
                    ('NEUTRAL', '😐', 'Moyen', 'متوسط'),
                    ('TIRED', '😔', 'Fatigué', 'متعب'),
                  ])
                    ConstrainedBox(
                      constraints: const BoxConstraints(minWidth: 72, minHeight: 48),
                      child: ChoiceChip(
                        key: Key('mood_strip_$moodKey'),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                        label: Text(
                          '$emoji ${isAr ? labelAr : labelFr}',
                          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        selected: today.mood == moodKey,
                        onSelected: (_) async {
                          final AuthSessionState s = ref.read(authSessionStateProvider);
                          if (s.userId == null) return;
                          final DailyCheckinModel updated = await ref
                              .read(checkinRepositoryProvider)
                              .confirmToday(s, s.userId!, mood: moodKey);
                          if (!mounted) return;
                          ref.read(todayCheckinStateProvider.notifier).state = updated;
                        },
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
