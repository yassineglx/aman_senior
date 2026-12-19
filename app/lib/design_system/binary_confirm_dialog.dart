import 'package:flutter/material.dart';
import 'aman_theme.dart';

class BinaryConfirmDialog extends StatelessWidget {
  const BinaryConfirmDialog({
    super.key,
    required this.title,
    required this.message,
    this.yesLabel = 'Oui',
    this.noLabel = 'Non',
    this.destructive = true,
  });

  final String title;
  final String message;
  final String yesLabel;
  final String noLabel;
  final bool destructive;

  static Future<bool> show(
    BuildContext context, {
    required String title,
    required String message,
    String yesLabel = 'Oui',
    String noLabel = 'Non',
    bool destructive = true,
  }) async {
    final bool? result = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => BinaryConfirmDialog(
        title: title,
        message: message,
        yesLabel: yesLabel,
        noLabel: noLabel,
        destructive: destructive,
      ),
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final Color yesColor = destructive ? AmanPalette.light.urgentSosRed : AmanPalette.light.checkinSuccess;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      title: Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
      content: Text(message, style: const TextStyle(fontSize: 18, height: 1.4)),
      actionsPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 16),
      actions: <Widget>[
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: yesColor,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => Navigator.of(context).pop(true),
              icon: const Icon(Icons.check_rounded, size: 26),
              label: Text(yesLabel, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(60),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
              onPressed: () => Navigator.of(context).pop(false),
              icon: const Icon(Icons.close_rounded, size: 26),
              label: Text(noLabel, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
      ],
    );
  }
}
