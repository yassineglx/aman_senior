import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class SeniorActionCardButton extends StatelessWidget {
  const SeniorActionCardButton({
    super.key,
    required this.icon,
    required this.label,
    this.subtitle,
    required this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.outlined = false,
    this.selected = false,
    this.isLoading = false,
    this.minHeight = 68,
  });

  final IconData icon;
  final String label;
  final String? subtitle;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final bool outlined;
  final bool selected;
  final bool isLoading;
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = backgroundColor ?? (outlined ? scheme.surface : scheme.primary);
    final Color fg = foregroundColor ?? (outlined ? scheme.primary : scheme.onPrimary);

    return Semantics(
      button: true,
      selected: selected,
      label: subtitle == null ? label : '$label, $subtitle',
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(24),
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: isLoading || onPressed == null
              ? null
              : () {
                  unawaited(HapticFeedback.mediumImpact());
                  onPressed!();
                },
          child: Container(
            constraints: BoxConstraints(minHeight: minHeight),
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 18, vertical: 14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: selected ? scheme.primary : (outlined ? fg.withValues(alpha: 0.7) : Colors.transparent),
                width: selected ? 2.5 : (outlined ? 1.5 : 0),
              ),
            ),
            child: Row(
              children: <Widget>[
                if (isLoading)
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(strokeWidth: 3, color: fg),
                  )
                else
                  Icon(icon, color: fg, size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        label,
                        style: TextStyle(color: fg, fontSize: 19, fontWeight: FontWeight.w700, height: 1.25),
                      ),
                      if (subtitle != null) ...<Widget>[
                        const SizedBox(height: 2),
                        Text(
                          subtitle!,
                          style: TextStyle(color: fg.withValues(alpha: 0.88), fontSize: 16, height: 1.3),
                        ),
                      ],
                    ],
                  ),
                ),
                if (selected) Icon(Icons.check_circle, color: scheme.primary, size: 28),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
