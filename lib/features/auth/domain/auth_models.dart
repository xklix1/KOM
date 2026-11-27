import 'package:kom/features/gear/domain/player_name_models.dart';

class AuthSessionInfo {
  const AuthSessionInfo({
    required this.userId,
    this.email,
    this.isAnonymous = false,
    this.companyName,
  });

  final String userId;
  final String? email;
  final bool isAnonymous;
  final String? companyName;

  bool get isGuest => isAnonymous || (email == null || email!.trim().isEmpty);
}

class AuthActionResult {
  const AuthActionResult({
    required this.userId,
    this.email,
    this.isAnonymous = false,
    this.requiresEmailConfirmation = false,
  });

  final String userId;
  final String? email;
  final bool isAnonymous;
  final bool requiresEmailConfirmation;
}

class AuthActionException implements Exception {
  const AuthActionException({
    required this.message,
    this.code,
    this.isOffline = false,
  });

  final String message;
  final String? code;
  final bool isOffline;

  @override
  String toString() => message;
}

final class AuthValidators {
  const AuthValidators._();

  static final RegExp _emailPattern = RegExp(
    r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
  );

  static String? validateEmail(String raw, {required bool isArabic}) {
    final String value = raw.trim();
    if (value.isEmpty) {
      return isArabic
          ? 'يرجى إدخال البريد الإلكتروني.'
          : 'Please enter your email address.';
    }
    if (!_emailPattern.hasMatch(value)) {
      return isArabic
          ? 'صيغة البريد الإلكتروني غير صحيحة.'
          : 'Please enter a valid email address.';
    }
    return null;
  }

  static String? validatePassword(String raw, {required bool isArabic}) {
    if (raw.isEmpty) {
      return isArabic ? 'يرجى إدخال كلمة المرور.' : 'Please enter a password.';
    }
    if (raw.length < 6) {
      return isArabic
          ? 'يجب أن تتكون كلمة المرور من 6 أحرف على الأقل.'
          : 'Password must be at least 6 characters.';
    }
    return null;
  }

  static String? validateConfirmPassword(
    String password,
    String confirmPassword, {
    required bool isArabic,
  }) {
    if (confirmPassword != password) {
      return isArabic
          ? 'كلمتا المرور غير متطابقتين.'
          : 'Passwords do not match.';
    }
    return null;
  }

  static String? validateCompanyName(String raw, {required bool isArabic}) {
    return PlayerNameValidator.validate(raw, isArabic: isArabic);
  }
}
