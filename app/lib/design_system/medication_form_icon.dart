import 'package:flutter/material.dart';
import 'aman_theme.dart';

/// Gentle visual pill/device shape icon badged with a crisp emerald checkmark when taken
/// (inspired by docs/design/inspiration/01-gentle-adherence-ring-and-pill-icons.png).
class MedicationFormIcon extends StatelessWidget {
  const MedicationFormIcon({
    super.key,
    required this.formIconKey,
    this.taken = false,
    this.size = 52,
  });

  final String formIconKey;
  final bool taken;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color bg, Color fg) = switch (formIconKey.toUpperCase()) {
      'INHALER' => (Icons.air_rounded, const Color(0xFFDBEAFE), const Color(0xFF1D4ED8)),
      'CAPSULE' => (Icons.medication_rounded, const Color(0xFFEDE9FE), const Color(0xFF6D28D9)),
      'PILL_OVAL' => (Icons.album_rounded, const Color(0xFFFEF3C7), const Color(0xFFB45309)),
      'DROPS' => (Icons.water_drop_rounded, const Color(0xFFE0F2FE), const Color(0xFF0369A1)),
      'INJECTION' => (Icons.vaccines_rounded, const Color(0xFFFCE7F3), const Color(0xFFBE185D)),
      'PATCH' => (Icons.healing_rounded, const Color(0xFFDCFCE7), const Color(0xFF15803D)),
      _ => (Icons.circle, const Color(0xFFFEE2E2), const Color(0xFFDC2626)),
    };

    return SizedBox(
      width: size + 6,
      height: size + 6,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(size * 0.34),
            ),
            child: Icon(icon, color: fg, size: size * 0.56),
          ),
          if (taken)
            PositionedDirectional(
              end: 0,
              top: 0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: AmanPalette.light.checkinSuccess,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: const Icon(Icons.check_rounded, color: Colors.white, size: 14),
              ),
            ),
        ],
      ),
    );
  }
}
