import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../core/voice_a11y/voice_and_a11y_engine.dart';
import '../../design_system/aman_theme.dart';
import '../../design_system/senior_scaffold.dart';
import 'checkin_repository.dart';

/// Matches reference screen 08-senior-checkin-mood-calendar-fr.png.
class CheckinCalendarScreen extends ConsumerStatefulWidget {
  const CheckinCalendarScreen({super.key});

  @override
  ConsumerState<CheckinCalendarScreen> createState() => _CheckinCalendarScreenState();
}

class _CheckinCalendarScreenState extends ConsumerState<CheckinCalendarScreen> {
  List<DailyCheckinModel> _history = <DailyCheckinModel>[];
  String? _selectedMood;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) {
      setState(() => _loading = false);
      return;
    }
    try {
      final List<DailyCheckinModel> items =
          await ref.read(checkinRepositoryProvider).fetchHistory(session, seniorId);
      if (!mounted) return;
      setState(() {
        _history = items;
        _selectedMood = ref.read(todayCheckinStateProvider)?.mood;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _setMood(String mood) async {
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final String? seniorId = session.userId;
    if (seniorId == null) return;
    final DailyCheckinModel updated =
        await ref.read(checkinRepositoryProvider).confirmToday(session, seniorId, mood: mood);
    if (!mounted) return;
    ref.read(todayCheckinStateProvider.notifier).state = updated;
    setState(() => _selectedMood = mood);
  }

  @override
  Widget build(BuildContext context) {
    final DailyCheckinModel? today = ref.watch(todayCheckinStateProvider);
    final Locale locale = ref.watch(a11yPreferencesProvider).locale;
    final bool isAr = locale.languageCode == 'ar';
    final DateTime now = DateTime.now();
    final int daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final Set<int> confirmedDays = <int>{};
    for (final DailyCheckinModel c in _history) {
      final DateTime? dt = DateTime.tryParse(c.localDate);
      if (dt != null && dt.year == now.year && dt.month == now.month) {
        confirmedDays.add(dt.day);
      }
    }
    if (today != null) {
      confirmedDays.add(now.day);
    }

    return SeniorScaffold(
      title: isAr ? 'تأكيدي اليومي' : 'Ma confirmation du jour',
      subtitle: isAr
          ? 'طمأنة أقاربك، بدون مراقبة.'
          : 'Rassurer vos proches, sans surveillance.',
      showHomeButton: true,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsetsDirectional.all(16),
              children: <Widget>[
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(18),
                    child: Column(
                      children: <Widget>[
                        Icon(
                          today != null ? Icons.check_box_rounded : Icons.favorite_outline_rounded,
                          size: 48,
                          color: today != null
                              ? AmanPalette.light.checkinSuccess
                              : AmanPalette.light.brandPrimary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          today != null
                              ? (isAr ? 'تم التأكيد — شكراً!' : "C'est confirmé — Merci !")
                              : (isAr ? 'اضغط لتأكيد يومك' : 'Non confirmé aujourd’hui'),
                          style: TextStyle(
                            color: today != null
                                ? AmanPalette.light.checkinSuccess
                                : AmanPalette.light.textPrimary,
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Text(
                          isAr
                              ? 'كيف حالك اليوم؟ (اختياري)'
                              : 'Comment vous sentez-vous ? (facultatif)',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            _MoodChip(
                              emoji: '😊',
                              label: isAr ? 'بخير' : 'Bien',
                              selected: _selectedMood == 'GOOD',
                              onTap: () => _setMood('GOOD'),
                            ),
                            const SizedBox(width: 8),
                            _MoodChip(
                              emoji: '😐',
                              label: isAr ? 'متوسط' : 'Moyen',
                              selected: _selectedMood == 'NEUTRAL',
                              onTap: () => _setMood('NEUTRAL'),
                            ),
                            const SizedBox(width: 8),
                            _MoodChip(
                              emoji: '😔',
                              label: isAr ? 'متعب' : 'Fatigué',
                              selected: _selectedMood == 'TIRED',
                              onTap: () => _setMood('TIRED'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsetsDirectional.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 8,
                          runSpacing: 4,
                          children: <Widget>[
                            Text(
                              '${now.month.toString().padLeft(2, '0')}/${now.year}',
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
                            ),
                            Text(
                              '${confirmedDays.length} / ${now.day} ${isAr ? 'أيام' : 'jours'} ✓',
                              style: TextStyle(
                                color: AmanPalette.light.checkinSuccess,
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 7,
                            mainAxisSpacing: 6,
                            crossAxisSpacing: 6,
                          ),
                          itemCount: daysInMonth,
                          itemBuilder: (BuildContext context, int index) {
                            final int day = index + 1;
                            final bool ok = confirmedDays.contains(day);
                            final bool isToday = day == now.day;
                            return Container(
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: ok
                                    ? AmanPalette.light.checkinSuccess.withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isToday
                                      ? AmanPalette.light.brandPrimary
                                      : (ok ? AmanPalette.light.checkinSuccess : AmanPalette.light.borderSubtle),
                                  width: isToday ? 2 : 1,
                                ),
                              ),
                              child: Text(
                                '$day',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: ok || isToday ? FontWeight.w800 : FontWeight.w500,
                                  color: ok
                                      ? AmanPalette.light.checkinSuccess
                                      : AmanPalette.light.textSecondary,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _MoodChip extends StatelessWidget {
  const _MoodChip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String emoji;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsetsDirectional.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: selected
                ? AmanPalette.light.checkinSuccess.withValues(alpha: 0.14)
                : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: selected ? AmanPalette.light.checkinSuccess : AmanPalette.light.borderSubtle,
              width: selected ? 2 : 1,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(emoji, style: const TextStyle(fontSize: 26)),
              const SizedBox(height: 4),
              Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}
