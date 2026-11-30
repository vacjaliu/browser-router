/// Strategy interface for matching a rule pattern against a parsed URI.
///
/// New matching strategies (e.g. regex or query-parameter matching) can be
/// added by implementing [PatternStrategy] and passing it to [RuleMatcher]
/// without modifying existing matchers (Open/Closed Principle).
abstract class PatternStrategy {
  const PatternStrategy();

  /// Returns whether this strategy handles [pattern].
  bool supports(String pattern);

  /// Returns true if [pattern] matches [host] (lowercase) and [path].
  bool matches(String pattern, String host, String path);
}

/// Matches `example.com`, `*.example.com`, `news.*.com`, and optional `/path` prefix.
class DomainPathStrategy extends PatternStrategy {
  const DomainPathStrategy();

  @override
  bool supports(String pattern) => pattern.isNotEmpty;

  @override
  bool matches(String rawPattern, String host, String path) {
    final pattern = rawPattern.trim().toLowerCase();
    if (pattern.isEmpty) return false;
    final slash = pattern.indexOf('/');
    final hostPat = slash >= 0 ? pattern.substring(0, slash) : pattern;
    final pathPat = slash >= 0 ? pattern.substring(slash) : '';

    bool domainMatch(String base) => host == base || host.endsWith('.$base');

    final bool hostOk;
    if (hostPat.startsWith('*.') && !hostPat.substring(2).contains('*')) {
      hostOk = domainMatch(hostPat.substring(2));
    } else if (hostPat.contains('*')) {
      final re = '^${hostPat.split('*').map(RegExp.escape).join('.*')}\$';
      hostOk = RegExp(re).hasMatch(host);
    } else {
      hostOk = domainMatch(hostPat);
    }
    if (!hostOk) return false;
    if (pathPat.isEmpty || pathPat == '/') return true;
    return path.toLowerCase().startsWith(pathPat);
  }
}

/// Composable rule matcher that delegates to registered [PatternStrategy]s.
class RuleMatcher {
  const RuleMatcher({
    this.strategies = const [DomainPathStrategy()],
  });

  static const defaultMatcher = RuleMatcher();

  final List<PatternStrategy> strategies;

  bool matches(String rawPattern, String url) {
    final uri = Uri.tryParse(url);
    if (uri == null || uri.host.isEmpty) return false;
    final host = uri.host.toLowerCase();
    final path = uri.path.isEmpty ? '/' : uri.path;
    final pattern = rawPattern.trim();
    if (pattern.isEmpty) return false;

    for (final strategy in strategies) {
      if (strategy.supports(pattern)) {
        return strategy.matches(pattern, host, path);
      }
    }
    return false;
  }
}
