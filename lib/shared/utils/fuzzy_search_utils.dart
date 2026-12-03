/// Utility class for typo-tolerant fuzzy matching (contain or like).
/// Supports accent stripping, substring matching, word token matching,
/// and Levenshtein distance matching for typos (e.g. 'paula' matches 'paila').
class FuzzySearchUtils {
  /// Calculates Levenshtein edit distance between two strings.
  static int levenshteinDistance(String s1, String s2) {
    if (s1 == s2) return 0;
    if (s1.isEmpty) return s2.length;
    if (s2.isEmpty) return s1.length;

    List<int> prev = List<int>.generate(s2.length + 1, (i) => i);
    List<int> curr = List<int>.filled(s2.length + 1, 0);

    for (int i = 0; i < s1.length; i++) {
      curr[0] = i + 1;
      for (int j = 0; j < s2.length; j++) {
        int cost = s1[i] == s2[j] ? 0 : 1;
        curr[j + 1] = [
          curr[j] + 1, // insertion
          prev[j + 1] + 1, // deletion
          prev[j] + cost // substitution
        ].reduce((a, b) => a < b ? a : b);
      }
      prev = List<int>.from(curr);
    }
    return prev[s2.length];
  }

  /// Normalizes string: trims, lowercases, and strips common French/Spanish accents.
  static String normalize(String str) {
    return str
        .toLowerCase()
        .replaceAll(RegExp(r'[éèêë]'), 'e')
        .replaceAll(RegExp(r'[àâä]'), 'a')
        .replaceAll(RegExp(r'[îï]'), 'i')
        .replaceAll(RegExp(r'[ôö]'), 'o')
        .replaceAll(RegExp(r'[ûüù]'), 'u')
        .replaceAll(RegExp(r'[ç]'), 'c')
        .replaceAll(RegExp(r'[ñ]'), 'n')
        .trim();
  }

  /// Returns true if [target] matches [query] using:
  /// 1. Direct contains (case & accent insensitive)
  /// 2. Tokenized contains across words
  /// 3. Typo tolerance with Levenshtein distance (e.g. "paula" matches "paila")
  static bool matches(String target, String query) {
    final cleanTarget = normalize(target);
    final cleanQuery = normalize(query);

    if (cleanQuery.isEmpty) return true;
    if (cleanTarget.isEmpty) return false;

    // 1. Exact contains check
    if (cleanTarget.contains(cleanQuery)) return true;

    // 2. Tokenize query words
    final queryTokens = cleanQuery
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    final targetTokens = cleanTarget
        .split(RegExp(r'[\s,•\-_/]+'))
        .where((t) => t.isNotEmpty)
        .toList();

    for (final qToken in queryTokens) {
      bool tokenMatched = false;

      // Check against all target words
      for (final tToken in targetTokens) {
        // Direct contains between tokens
        if (tToken.contains(qToken) || qToken.contains(tToken)) {
          tokenMatched = true;
          break;
        }

        // Fuzzy typo tolerance for words of at least 3 characters
        final maxLen = qToken.length > tToken.length ? qToken.length : tToken.length;
        final minLen = qToken.length < tToken.length ? qToken.length : tToken.length;
        if (minLen >= 3) {
          final dist = levenshteinDistance(qToken, tToken);
          // Allow 1 mistake for words of length 3-5, 2 mistakes for longer words
          final allowedErrors = maxLen <= 5 ? 1 : 2;
          if (dist <= allowedErrors) {
            tokenMatched = true;
            break;
          }
        }
      }

      if (!tokenMatched) {
        // If single query token is at least 4 chars, test distance against entire target
        if (qToken.length >= 4) {
          final dist = levenshteinDistance(cleanTarget, qToken);
          if (dist <= 2) return true;
        }
        return false;
      }
    }

    return true;
  }
}
