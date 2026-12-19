import 'package:flutter/material.dart';
import 'aman_theme.dart';

class NonMedicalDisclaimerCard extends StatelessWidget {
  const NonMedicalDisclaimerCard({super.key, this.locale});

  final Locale? locale;

  @override
  Widget build(BuildContext context) {
    final Locale active = locale ?? Localizations.localeOf(context);
    final String text = switch (active.toString()) {
      'ar' => 'أداة مساعدة يومية — زر الطوارئ SOS ينبه أقاربك المختارين ولا يتصل بخدمات الإسعاف.',
      'ar_MA' => 'تطبيق للمعاونة اليومية — زر SOS كيعلم عائلتك اللي ختاريتي وماكيعيطش للإسعاف.',
      _ => "Outil d'assistance quotidienne — le bouton SOS prévient vos proches choisis et ne contacte pas les services d'urgence.",
    };

    return Semantics(
      label: text,
      child: Container(
        padding: const EdgeInsetsDirectional.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF3C7),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AmanPalette.light.warningAmber, width: 1.5),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Icon(Icons.info_outline_rounded, color: AmanPalette.light.warningAmber, size: 26),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                text,
                style: TextStyle(
                  color: AmanPalette.light.textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
