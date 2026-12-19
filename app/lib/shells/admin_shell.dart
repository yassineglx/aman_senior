import 'package:flutter/material.dart';

class AdminConsoleShell extends StatelessWidget {
  const AdminConsoleShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Aman Senior — Administration Technique')),
      body: const Center(
        child: Text('Supervision sans accès aux données personnelles (RF-6.1 / FE-08)'),
      ),
    );
  }
}
