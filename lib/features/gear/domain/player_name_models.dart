import 'dart:math' as math;

import 'package:kom/features/boot/domain/boot_models.dart';
import 'package:kom/features/chat/domain/chat_profanity_filter.dart';

class PlayerNameActionException implements Exception {
  const PlayerNameActionException({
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

class NameAvailabilityResult {
  const NameAvailabilityResult({
    required this.available,
    required this.message,
    required this.cleanName,
    this.reason,
  });

  final bool available;
  final String? reason;
  final String message;
  final String cleanName;

  factory NameAvailabilityResult.fromJson(Map<Object?, Object?> raw) {
    final Object? availRaw = raw['available'];
    final bool available = availRaw is bool
        ? availRaw
        : (availRaw?.toString().trim().toLowerCase() == 'true');
    final String? reason = raw['reason']?.toString().trim();
    final String message =
        raw['message']?.toString().trim() ?? (available ? '' : 'الاسم غير متاح.');
    final String cleanName = raw['clean_name']?.toString().trim() ?? '';
    return NameAvailabilityResult(
      available: available,
      reason: reason == null || reason.isEmpty ? null : reason,
      message: message,
      cleanName: cleanName,
    );
  }
}

class PlayerNameUpdateResult {
  const PlayerNameUpdateResult({
    required this.displayName,
    required this.bullionSpent,
    required this.isFirstChoice,
    required this.nameChangeCount,
    required this.profile,
    required this.serverNowUtc,
  });

  final String displayName;
  final int bullionSpent;
  final bool isFirstChoice;
  final int nameChangeCount;
  final PlayerProfile profile;
  final DateTime serverNowUtc;
}

final class PlayerNameValidator {
  const PlayerNameValidator._();

  static const int minLength = 3;
  static const int maxLength = 20;
  static const int renameBullionCost = 100;

  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _allowedCharsRegex = RegExp(
    r'^[A-Za-z0-9 _\u0621-\u063A\u0641-\u064A\u0671-\u06D3\u0660-\u0669\u06F0-\u06F9-]+$',
  );
  static final RegExp _hasLetterRegex = RegExp(
    r'[A-Za-z\u0621-\u063A\u0641-\u064A\u0671-\u06D3]',
  );

  static const Set<String> _defaultNormalizedNames = <String>{
    '',
    'شركة ناشئة',
    'رائد أعمال',
    'الشركة الأم',
    'عضو حشد',
    'لاعب',
    'commander',
    'player',
    'startup company',
    'new player',
    'parent hq',
  };

  static const Set<String> _reservedNormalizedNames = <String>{
    'admin',
    'administrator',
    'moderator',
    'mod',
    'support',
    'system',
    'official',
    'kom',
    'kings of money',
    'ملوك المال',
    'arab empire',
    'إمبراطورية العرب',
    'الإدارة',
    'الادارة',
    'الدعم',
    'الدعم الفني',
    'مشرف',
    'المشرف',
    'النظام',
  };

  static const List<String> _arabicBaseNames = <String>[
    'السلطان سيف',
    'الفاتح طارق',
    'أمير النخبة',
    'صقر المجد',
    'قائد العاصفة',
    'سيد الإمبراطورية',
    'درع السيادة',
    'ذئب الأسواق',
    'فارس التاج',
    'نجم القمة',
    'شهاب الملوك',
    'عميد المال',
    'بارون الذهب',
    'أسد المعركة',
    'رمح الشرق',
  ];

  static const List<String> _englishBaseNames = <String>[
    'ApexTitan',
    'GoldBaron',
    'SultanZero',
    'IronVanguard',
    'CrownFalcon',
    'RoyalCipher',
    'SovereignRex',
    'MetroCaesar',
    'StormMagnate',
    'ShadowEmperor',
    'PrimeViceroy',
    'ObsidianKing',
  ];

  static String normalizeWhitespace(String raw) {
    return raw.trim().replaceAll(_whitespaceRegex, ' ');
  }

  static String normalizedKey(String raw) {
    return normalizeWhitespace(raw).toLowerCase();
  }

  static bool isDefaultOrEmptyName(String? raw) {
    final String key = normalizedKey(raw ?? '');
    return _defaultNormalizedNames.contains(key);
  }

  static bool isReservedName(String? raw) {
    final String key = normalizedKey(raw ?? '');
    return _defaultNormalizedNames.contains(key) ||
        _reservedNormalizedNames.contains(key);
  }

  static String? validate(String raw, {required bool isArabic}) {
    final String clean = normalizeWhitespace(raw);
    if (clean.isEmpty) {
      return isArabic
          ? 'يرجى إدخال اسم اللاعب أو القائد.'
          : 'Please enter your player or commander name.';
    }
    if (clean.length < minLength || clean.length > maxLength) {
      return isArabic
          ? 'يجب أن يكون الاسم بين $minLength و$maxLength حرفاً.'
          : 'Name must be between $minLength and $maxLength characters.';
    }

    final ProfanityCheckResult profanity = ChatProfanityFilter.evaluate(clean);
    if (profanity.hasDisallowedEmoji) {
      return isArabic
          ? 'لا يُسمح باستخدام الإيموجي في الاسم.'
          : 'Emojis are not allowed in the player name.';
    }
    if (profanity.hasProfanity) {
      return isArabic
          ? 'هذا الاسم يحتوي على ألفاظ غير لائقة.'
          : 'This name contains prohibited terms.';
    }

    if (!_allowedCharsRegex.hasMatch(clean) ||
        !_hasLetterRegex.hasMatch(clean)) {
      return isArabic
          ? 'يسمح فقط بالحروف العربية والإنجليزية والأرقام والشرطة والمسافات.'
          : 'Use Arabic/English letters, numbers, spaces, _ or - only.';
    }

    if (isReservedName(clean)) {
      return isArabic
          ? 'هذا الاسم محجوز للنظام ولا يمكن استخدامه.'
          : 'This name is reserved and cannot be used.';
    }

    return null;
  }

  static String suggestRandomName({
    required bool isArabic,
    math.Random? random,
  }) {
    final math.Random rng = random ?? math.Random();
    final List<String> pool = isArabic ? _arabicBaseNames : _englishBaseNames;
    final String base = pool[rng.nextInt(pool.length)];
    final int suffix = 10 + rng.nextInt(989);
    final String candidate = '$base $suffix';
    if (candidate.length <= maxLength) {
      return candidate;
    }
    final String compact = '$base$suffix';
    if (compact.length <= maxLength) {
      return compact;
    }
    return base.substring(0, math.min(base.length, maxLength));
  }
}
