enum UpdateRequirement {
  none,
  optional,
  forced,
}

final class SemverComparator {
  const SemverComparator._();

  static int compare(String a, String b) {
    final List<int> partsA = _parseVersion(a);
    final List<int> partsB = _parseVersion(b);
    for (int i = 0; i < 3; i++) {
      final int diff = partsA[i].compareTo(partsB[i]);
      if (diff != 0) {
        return diff;
      }
    }
    return 0;
  }

  static UpdateRequirement evaluate({
    required String currentVersion,
    required String minSupportedVersion,
    required String latestVersion,
  }) {
    if (compare(currentVersion, minSupportedVersion) < 0) {
      return UpdateRequirement.forced;
    }
    if (compare(currentVersion, latestVersion) < 0) {
      return UpdateRequirement.optional;
    }
    return UpdateRequirement.none;
  }

  static List<int> _parseVersion(String raw) {
    final String strippedBuild = raw.trim().split('+').first;
    final String core = strippedBuild.split('-').first;
    final List<String> segments = core.split('.');

    int segmentAt(int index) {
      if (index >= segments.length) {
        return 0;
      }
      final String digitsOnly = segments[index].replaceAll(
        RegExp(r'[^0-9]'),
        '',
      );
      if (digitsOnly.isEmpty) {
        return 0;
      }
      return int.tryParse(digitsOnly) ?? 0;
    }

    return <int>[segmentAt(0), segmentAt(1), segmentAt(2)];
  }
}
