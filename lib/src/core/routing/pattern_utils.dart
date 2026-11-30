import 'rule_matcher.dart';

/// Turns user input (a domain, a pasted URL, a glob…) into a stored pattern.
/// Returns null if the input cannot be a valid pattern.
String? normalizePattern(String input) {
  var s = input.trim().toLowerCase();
  if (s.isEmpty) return null;
  final schemeIdx = s.indexOf('://');
  if (schemeIdx >= 0) s = s.substring(schemeIdx + 3);
  s = s.split(RegExp(r'[?#]')).first;
  final slash = s.indexOf('/');
  var host = slash >= 0 ? s.substring(0, slash) : s;
  var path = slash >= 0 ? s.substring(slash) : '';
  if (host.contains('@')) host = host.substring(host.lastIndexOf('@') + 1);
  host = host.replaceFirst(RegExp(r':\d+$'), '');
  if (host.startsWith('www.')) host = host.substring(4);
  while (path.endsWith('/')) {
    path = path.substring(0, path.length - 1);
  }
  if (host.isEmpty || host.contains(RegExp(r'[\s/\\]'))) return null;
  if (!RegExp(r'^[a-z0-9*.\-\u0080-\uffff]+$').hasMatch(host)) return null;
  if (host == '*' || host == '*.') return null;
  return host + path;
}

/// Suggested patterns for a URL, most specific first:
/// `mp.weixin.qq.com` -> `['mp.weixin.qq.com', 'weixin.qq.com', 'qq.com']`.
List<String> suggestPatterns(String url) {
  final uri = Uri.tryParse(url);
  var host = uri?.host.toLowerCase() ?? '';
  if (host.isEmpty) return [];
  if (host.startsWith('www.')) host = host.substring(4);
  if (RegExp(r'^[\d.]+$').hasMatch(host) || !host.contains('.')) return [host];

  final labels = host.split('.');
  const secondLevel = {'com', 'net', 'org', 'gov', 'edu', 'co', 'ac', 'ne', 'or'};
  var minLabels = 2;
  if (labels.length >= 3 &&
      secondLevel.contains(labels[labels.length - 2]) &&
      labels.last.length == 2) {
    minLabels = 3;
  }
  final out = <String>[];
  for (var i = 0; labels.length - i >= minLabels; i++) {
    out.add(labels.sublist(i).join('.'));
  }
  return out.isEmpty ? [host] : out;
}

/// Convenience helper delegating to [RuleMatcher.defaultMatcher].
bool matchesPattern(String rawPattern, String url) =>
    RuleMatcher.defaultMatcher.matches(rawPattern, url);

/// Extracts the first http(s) URL from arbitrary text (e.g. a shared message).
String? extractUrl(String text) {
  final m = RegExp(r'''https?://[^\s<>"'，。、）】]+''', caseSensitive: false)
      .firstMatch(text);
  if (m != null) return m.group(0);
  final t = text.trim();
  if (t.isNotEmpty && !t.contains(' ') && t.contains('.')) return 'https://$t';
  return null;
}
