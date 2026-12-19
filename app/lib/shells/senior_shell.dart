import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'senior_home_slots.dart';

class SeniorShell extends ConsumerWidget {
  const SeniorShell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final WidgetBuilder nextMed = ref.watch(nextMedicationSlotProvider);
    final WidgetBuilder dailyCheckin = ref.watch(dailyCheckinSlotProvider);
    final WidgetBuilder quickContacts = ref.watch(quickContactsSlotProvider);
    final WidgetBuilder assistanceBar = ref.watch(assistanceAndVoiceBarSlotProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Aman Senior'),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsetsDirectional.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              nextMed(context),
              const SizedBox(height: 12),
              dailyCheckin(context),
              const SizedBox(height: 12),
              quickContacts(context),
              const Spacer(),
              assistanceBar(context),
            ],
          ),
        ),
      ),
    );
  }
}
