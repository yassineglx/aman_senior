// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'أمان سينيور';

  @override
  String get dignityTagline => 'طمأنينة لعائلتك، بدون مراقبة.';

  @override
  String get homeButton => 'الرئيسية';

  @override
  String get imOkayOneTap => 'أنا بخير';

  @override
  String get undoAction => 'تراجع (10 ث)';

  @override
  String get nonMedicalDisclaimer =>
      'أداة مساعدة يومية — زر الطوارئ ينبه أقاربك المختارين ولا يتصل بخدمات الإسعاف.';

  @override
  String get maskedSectionNotice => 'غير مشارك — احتراماً للخصوصية الشخصية.';
}

/// The translations for Arabic, as used in Morocco (`ar_MA`).
class AppLocalizationsArMa extends AppLocalizationsAr {
  AppLocalizationsArMa() : super('ar_MA');

  @override
  String get appTitle => 'أمان سينيور';

  @override
  String get dignityTagline => 'طمأنينة لعائلتك بلا مراقبة.';

  @override
  String get homeButton => 'الرئيسية';

  @override
  String get imOkayOneTap => 'أنا بيخير';

  @override
  String get undoAction => 'تراجع (10 ث)';

  @override
  String get nonMedicalDisclaimer =>
      'تطبيق للمعاونة اليومية — زر SOS كيعلم عائلتك اللي ختاريتي وماكيعيطش للإسعاف.';

  @override
  String get maskedSectionNotice => 'مامشاركش — احتراماً للخصوصية ديالو.';
}
