class ProfanityCheckResult {
  const ProfanityCheckResult({
    required this.isClean,
    required this.hasProfanity,
    required this.hasDisallowedEmoji,
    required this.sanitizedText,
    required this.matchedTerms,
  });

  final bool isClean;
  final bool hasProfanity;
  final bool hasDisallowedEmoji;
  final String sanitizedText;
  final List<String> matchedTerms;
}

final class ChatProfanityFilter {
  const ChatProfanityFilter._();

  static final RegExp _arabicDiacriticsRegex = RegExp(r'[\u064B-\u065F\u0670\u0640]');
  static final RegExp _whitespaceRegex = RegExp(r'\s+');
  static final RegExp _emojiRegex = RegExp(
    r'[\uD83C-\uDBFF][\uDC00-\uDFFF]|[\u2600-\u27BF]',
  );

  static const List<String> _blockedTerms = <String>[
    'نصاب',
    'سارق',
    'غبي',
    'حمار',
    'كلب',
    'تافه',
    'لعنه',
    'منحط',
    'وسخ',
    'scam',
    'scammer',
    'cheat',
    'cheater',
    'idiot',
    'moron',
    'spam_scam_test',
  ];

  static ProfanityCheckResult evaluate(String rawText) {
    final String trimmed = rawText.trim().replaceAll(_whitespaceRegex, ' ');
    final bool hasEmoji = _emojiRegex.hasMatch(trimmed);
    final String normalized = _normalize(trimmed);

    final List<String> matched = <String>[];
    for (final String term in _blockedTerms) {
      final String normalizedTerm = _normalize(term);
      if (normalizedTerm.isNotEmpty && normalized.contains(normalizedTerm)) {
        matched.add(term);
      }
    }

    final bool hasProfanity = matched.isNotEmpty;
    return ProfanityCheckResult(
      isClean: !hasProfanity && !hasEmoji,
      hasProfanity: hasProfanity,
      hasDisallowedEmoji: hasEmoji,
      sanitizedText: trimmed,
      matchedTerms: matched,
    );
  }

  static String _normalize(String input) {
    final String stripped = input
        .toLowerCase()
        .replaceAll(_arabicDiacriticsRegex, '')
        .replaceAll('أ', 'ا')
        .replaceAll('إ', 'ا')
        .replaceAll('آ', 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll('ى', 'ي');
    return stripped.replaceAll(RegExp(r'[^\p{L}\p{N}_ ]', unicode: true), ' ');
  }
}
