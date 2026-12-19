import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Collision-free Senior Home Slot Providers:
/// FE-03 overrides [nextMedicationSlotProvider],
/// FE-04 overrides [dailyCheckinSlotProvider],
/// FE-05 overrides [quickContactsSlotProvider] and [assistanceAndVoiceBarSlotProvider].
/// Zero parallel edits to senior_shell.dart!
final Provider<WidgetBuilder> nextMedicationSlotProvider = Provider<WidgetBuilder>(
  (Ref ref) => (BuildContext context) => const SizedBox.shrink(),
);

final Provider<WidgetBuilder> dailyCheckinSlotProvider = Provider<WidgetBuilder>(
  (Ref ref) => (BuildContext context) => const SizedBox.shrink(),
);

final Provider<WidgetBuilder> quickContactsSlotProvider = Provider<WidgetBuilder>(
  (Ref ref) => (BuildContext context) => const SizedBox.shrink(),
);

final Provider<WidgetBuilder> assistanceAndVoiceBarSlotProvider = Provider<WidgetBuilder>(
  (Ref ref) => (BuildContext context) => const SizedBox.shrink(),
);
