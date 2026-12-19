import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session/session_and_api_engine.dart';
import '../../design_system/aman_theme.dart';

/// Matches reference screen 15-caregiver-stats-adherence-dark-fr.png (98% circular adherence ring).
class CaregiverAdherenceReportScreen extends ConsumerStatefulWidget {
  const CaregiverAdherenceReportScreen({
    super.key,
    required this.seniorId,
    required this.seniorName,
  });

  final String seniorId;
  final String seniorName;

  @override
  ConsumerState<CaregiverAdherenceReportScreen> createState() =>
      _CaregiverAdherenceReportScreenState();
}

class _CaregiverAdherenceReportScreenState
    extends ConsumerState<CaregiverAdherenceReportScreen> {
  int _days = 7;
  bool _loading = true;
  Map<String, dynamic>? _stats;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final AuthSessionState session = ref.read(authSessionStateProvider);
    final SessionAndApiEngine api = ref.read(sessionAndApiEngineProvider);
    try {
      final Response<Map<String, dynamic>> res = await api.dio.get<Map<String, dynamic>>(
        '/api/v1/seniors/${widget.seniorId}/stats?days=$_days',
        options: api.authHeaders(session.accessToken),
      );
      if (mounted) {
        setState(() {
          _stats = res.data;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Impossible de charger les statistiques.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final AmanPalette p = isDark ? AmanPalette.dark : AmanPalette.light;
    final Map<String, dynamic>? medStats =
        (_stats?['medicationAdherence'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>();
    final Map<String, dynamic>? chkStats =
        (_stats?['checkinRegularity'] as Map<dynamic, dynamic>?)?.cast<String, dynamic>();
    final int ringPercent = (medStats?['adherenceRatePercent'] as num?)?.toInt() ??
        (chkStats?['regularityRatePercent'] as num?)?.toInt() ??
        0;
    final List<dynamic> daily = (chkStats?['dailyBreakdown'] as List<dynamic>?) ??
        (medStats?['dailyBreakdown'] as List<dynamic>?) ??
        <dynamic>[];

    return Scaffold(
      appBar: AppBar(
        title: Text('Suivi & Régularité — ${widget.seniorName.split(' ').take(2).join(' ')}'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(child: Text(_error!))
              : ListView(
                  padding: const EdgeInsetsDirectional.all(16),
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('7 jours', style: TextStyle(fontWeight: FontWeight.w800))),
                            selected: _days == 7,
                            onSelected: (_) {
                              setState(() => _days = 7);
                              _load();
                            },
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text('30 jours', style: TextStyle(fontWeight: FontWeight.w800))),
                            selected: _days == 30,
                            onSelected: (_) {
                              setState(() => _days = 30);
                              _load();
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Card(
                      margin: EdgeInsets.zero,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.all(24),
                        child: Column(
                          children: <Widget>[
                            SizedBox(
                              width: 164,
                              height: 164,
                              child: Stack(
                                alignment: Alignment.center,
                                children: <Widget>[
                                  SizedBox(
                                    width: 164,
                                    height: 164,
                                    child: CircularProgressIndicator(
                                      value: (ringPercent.clamp(0, 100)) / 100.0,
                                      strokeWidth: 14,
                                      backgroundColor: p.borderSubtle.withValues(alpha: 0.4),
                                      color: p.checkinSuccess,
                                      strokeCap: StrokeCap.round,
                                    ),
                                  ),
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Text(
                                        '$ringPercent%',
                                        key: const Key('adherence_ring_percent'),
                                        style: TextStyle(
                                          fontSize: 40,
                                          fontWeight: FontWeight.w900,
                                          color: p.checkinSuccess,
                                        ),
                                      ),
                                      Text(
                                        medStats != null ? 'Prises suivies' : 'Confirmations',
                                        style: TextStyle(color: p.textSecondary, fontSize: 13),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            if (medStats != null)
                              Text(
                                '${medStats['takenCount'] ?? 0} prises confirmées • '
                                '${medStats['missedCount'] ?? 0} manquées',
                                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                              )
                            else
                              const Text(
                                "Médicaments non partagés — respect de l'espace personnel",
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 15),
                              ),
                            if (chkStats != null) ...<Widget>[
                              const SizedBox(height: 4),
                              Text(
                                '${chkStats['confirmedDays'] ?? 0} / ${chkStats['totalActiveDays'] ?? _days} jours « Je vais bien »',
                                style: TextStyle(color: p.textSecondary, fontSize: 15),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (daily.isNotEmpty)
                      Card(
                        margin: EdgeInsets.zero,
                        child: Padding(
                          padding: const EdgeInsetsDirectional.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'Régularité quotidienne ($_days jours)',
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 14),
                              SizedBox(
                                height: 84,
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: daily.take(7).map((dynamic item) {
                                    final Map<String, dynamic> row =
                                        (item as Map<dynamic, dynamic>).cast<String, dynamic>();
                                    final bool ok = row['confirmed'] == true ||
                                        ((row['taken'] as num?)?.toInt() ?? 0) > 0;
                                    final String date = row['date'] as String? ?? '';
                                    final String dayLabel = date.length >= 2
                                        ? date.substring(date.length - 2)
                                        : '';
                                    return Expanded(
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.end,
                                        children: <Widget>[
                                          Container(
                                            height: ok ? 56 : 16,
                                            margin: const EdgeInsets.symmetric(horizontal: 4),
                                            decoration: BoxDecoration(
                                              color: ok ? p.brandPrimary : p.borderSubtle,
                                              borderRadius: BorderRadius.circular(8),
                                            ),
                                          ),
                                          const SizedBox(height: 4),
                                          Text(dayLabel, style: const TextStyle(fontSize: 12)),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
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
