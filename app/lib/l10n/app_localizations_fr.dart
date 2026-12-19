// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Aman Senior';

  @override
  String get dignityTagline => 'Rassurer vos proches, sans surveillance.';

  @override
  String get homeButton => 'Accueil';

  @override
  String get imOkayOneTap => 'Je vais bien';

  @override
  String get undoAction => 'Annuler (10s)';

  @override
  String get nonMedicalDisclaimer =>
      'Outil d\'assistance quotidienne — le bouton SOS prévient vos proches choisis et ne contacte pas les services d\'urgence.';

  @override
  String get maskedSectionNotice =>
      'Non partagé — respect de l\'espace personnel.';
}
