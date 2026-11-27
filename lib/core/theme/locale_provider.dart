import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:kom/core/constants/app_constants.dart';

final StateProvider<Locale> localeProvider = StateProvider<Locale>(
  (Ref ref) => AppConstants.arabicLocale,
);
