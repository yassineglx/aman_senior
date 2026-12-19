import 'package:flutter/material.dart';

class CaregiverShell extends StatelessWidget {
  const CaregiverShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aman Senior — Proche Aidant')),
      body: const Center(
        child: Text('Tableau de bord bienveillant (FE-06 / FE-08)'),
      ),
    );
  }
}
