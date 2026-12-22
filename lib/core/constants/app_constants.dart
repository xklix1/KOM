import 'package:flutter/material.dart';

final class AppConstants {
  const AppConstants._();

  static const String appTitleAr = 'إمبراطورية العرب';
  static const String appTitleEn = 'Arab Empire';
  static const String appCode = 'KOM';

  static const Locale arabicLocale = Locale('ar');
  static const Locale englishLocale = Locale('en');

  static const List<Locale> supportedLocales = <Locale>[
    arabicLocale,
    englishLocale,
  ];
}
