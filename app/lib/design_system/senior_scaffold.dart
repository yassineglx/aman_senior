import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/voice_a11y/voice_and_a11y_engine.dart';
import 'aman_theme.dart';

class SeniorScaffold extends ConsumerWidget {
  const SeniorScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.showHomeButton = false,
    this.onHomePressed,
    this.headerColor,
    required this.body,
  });

  final String title;
  final String? subtitle;
  final bool showHomeButton;
  final VoidCallback? onHomePressed;
  final Color? headerColor;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final A11yPreferencesState prefs = ref.watch(a11yPreferencesProvider);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = headerColor ?? scheme.primary;
    final Color fg = bg.computeLuminance() > 0.5 ? AmanPalette.light.textPrimary : Colors.white;

    return Scaffold(
      body: Column(
        children: <Widget>[
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: const BorderRadiusDirectional.only(
                bottomStart: Radius.circular(28),
                bottomEnd: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 20, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 12,
                      runSpacing: 8,
                      children: <Widget>[
                        if (showHomeButton)
                          TextButton.icon(
                            style: TextButton.styleFrom(
                              foregroundColor: fg,
                              backgroundColor: Colors.white.withValues(alpha: 0.18),
                              minimumSize: const Size(48, 48),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                              padding: const EdgeInsetsDirectional.symmetric(horizontal: 14, vertical: 8),
                            ),
                            onPressed: onHomePressed ?? () => Navigator.of(context).maybePop(),
                            icon: const Icon(Icons.arrow_back),
                            label: Text(
                              prefs.locale.languageCode == 'ar' ? 'الرئيسية' : 'Accueil',
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                            ),
                          )
                        else
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Icon(Icons.volunteer_activism_rounded, color: fg, size: 28),
                              const SizedBox(width: 8),
                              Text(
                                prefs.locale.languageCode == 'ar' ? 'أمان سينيور' : 'Aman Senior',
                                style: TextStyle(color: fg, fontSize: 22, fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        _LocalePill(currentLocale: prefs.locale, fg: fg),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      style: TextStyle(color: fg, fontSize: 24, fontWeight: FontWeight.w800, height: 1.25),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        subtitle!,
                        style: TextStyle(color: fg.withValues(alpha: 0.92), fontSize: 17, height: 1.35),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: body,
            ),
          ),
        ],
      ),
    );
  }
}

class _LocalePill extends ConsumerWidget {
  const _LocalePill({required this.currentLocale, required this.fg});

  final Locale currentLocale;
  final Color fg;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final String label = switch (currentLocale.toString()) {
      'ar' => 'عربي',
      'ar_MA' => 'دارجة',
      _ => 'FR',
    };
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        foregroundColor: fg,
        side: BorderSide(color: fg.withValues(alpha: 0.65), width: 1.5),
        backgroundColor: Colors.white.withValues(alpha: 0.14),
        minimumSize: const Size(64, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
        padding: const EdgeInsetsDirectional.symmetric(horizontal: 12),
      ),
      onPressed: () {
        final Locale next = switch (currentLocale.toString()) {
          'fr' => const Locale('ar'),
          'ar' => const Locale('ar', 'MA'),
          _ => const Locale('fr'),
        };
        ref.read(a11yPreferencesProvider.notifier).setLocale(next);
      },
      icon: const Icon(Icons.language, size: 20),
      label: Text(label, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
    );
  }
}
