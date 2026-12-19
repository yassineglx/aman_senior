import 'package:flutter/material.dart';
import '../design_system/aman_theme.dart';

class PermissionToggleTile extends StatelessWidget {
  const PermissionToggleTile({
    super.key,
    required this.icon,
    required this.iconBackground,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.enabled,
    required this.onChanged,
    this.helperText,
  });

  final IconData icon;
  final Color iconBackground;
  final Color iconColor;
  final String label;
  final bool value;
  final bool enabled;
  final ValueChanged<bool> onChanged;
  final String? helperText;

  @override
  Widget build(BuildContext context) {
    final String badgeText = value ? 'Autorisé' : 'Masqué';
    final Color badgeBg = value ? const Color(0xFFE9F5EE) : const Color(0xFFEFF2F5);
    final Color badgeFg = value ? AmanPalette.light.checkinSuccess : AmanPalette.light.textSecondary;

    return Semantics(
      toggled: value,
      enabled: enabled,
      label: '$label, $badgeText',
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: enabled ? () => onChanged(!value) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 64),
          padding: const EdgeInsetsDirectional.symmetric(horizontal: 10, vertical: 10),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: iconBackground,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w600,
                        color: enabled ? Theme.of(context).colorScheme.onSurface : AmanPalette.light.textSecondary,
                        height: 1.25,
                      ),
                    ),
                    if (helperText != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        helperText!,
                        style: TextStyle(fontSize: 13, color: AmanPalette.light.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Switch(
                value: value,
                onChanged: enabled ? onChanged : null,
              ),
              Container(
                constraints: const BoxConstraints(minWidth: 74),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeText,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: badgeFg, fontSize: 13, fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
