final class NumberFormatter {
  const NumberFormatter._();

  static String compact(int value) {
    final bool isNegative = value < 0;
    final int abs = value.abs();
    final String sign = isNegative ? '-' : '';

    if (abs >= 1000000000) {
      return '$sign${_formatDecimal(abs / 1000000000)}B';
    }
    if (abs >= 1000000) {
      return '$sign${_formatDecimal(abs / 1000000)}M';
    }
    if (abs >= 10000) {
      return '$sign${_formatDecimal(abs / 1000)}K';
    }
    return '$sign${full(abs)}';
  }

  static String full(int value) {
    final bool isNegative = value < 0;
    final String digits = value.abs().toString();
    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      final int reverseIndex = digits.length - i;
      if (i > 0 && reverseIndex % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(digits[i]);
    }
    return isNegative ? '-$buffer' : buffer.toString();
  }

  static String _formatDecimal(double raw) {
    final String twoDecimals = raw.toStringAsFixed(2);
    if (twoDecimals.endsWith('.00')) {
      return twoDecimals.substring(0, twoDecimals.length - 3);
    }
    if (twoDecimals.endsWith('0')) {
      return twoDecimals.substring(0, twoDecimals.length - 1);
    }
    return twoDecimals;
  }
}
