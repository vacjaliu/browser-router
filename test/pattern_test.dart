import 'package:browser_router/src/core/routing/pattern_utils.dart';
import 'package:browser_router/src/core/routing/rule_matcher.dart';
import 'package:browser_router/src/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

class _PrefixRegexStrategy extends PatternStrategy {
  const _PrefixRegexStrategy();

  @override
  bool supports(String pattern) => pattern.startsWith('re:');

  @override
  bool matches(String pattern, String host, String path) =>
      RegExp(pattern.substring(3)).hasMatch('$host$path');
}

void main() {
  group('normalizePattern', () {
    test('strips scheme, www, path slash, query and port', () {
      expect(normalizePattern('https://www.GitHub.com/'), 'github.com');
      expect(
        normalizePattern('http://example.com:8080/a/b/?x=1#y'),
        'example.com/a/b',
      );
      expect(normalizePattern('  mp.weixin.qq.com '), 'mp.weixin.qq.com');
      expect(normalizePattern('*.google.com'), '*.google.com');
    });

    test('rejects invalid input', () {
      expect(normalizePattern(''), isNull);
      expect(normalizePattern('hello world'), isNull);
      expect(normalizePattern('*'), isNull);
    });
  });

  group('suggestPatterns', () {
    test('walks up to the registrable domain', () {
      expect(
        suggestPatterns('https://mp.weixin.qq.com/s/abc'),
        ['mp.weixin.qq.com', 'weixin.qq.com', 'qq.com'],
      );
      expect(suggestPatterns('https://www.x.com/home'), ['x.com']);
      expect(
        suggestPatterns('https://news.sina.com.cn/'),
        ['news.sina.com.cn', 'sina.com.cn'],
      );
    });
  });

  group('RuleMatcher', () {
    test('domain includes subdomains', () {
      expect(matchesPattern('qq.com', 'https://mp.weixin.qq.com/s/1'), isTrue);
      expect(matchesPattern('qq.com', 'https://qq.com'), isTrue);
      expect(matchesPattern('qq.com', 'https://notqq.com'), isFalse);
      expect(matchesPattern('*.qq.com', 'https://qq.com'), isTrue);
    });

    test('glob and path', () {
      expect(matchesPattern('news.*.com', 'https://news.foo.com/a'), isTrue);
      expect(matchesPattern('news.*.com', 'https://www.foo.com/a'), isFalse);
      expect(
        matchesPattern('x.com/elonmusk', 'https://x.com/elonmusk/status/1'),
        isTrue,
      );
      expect(matchesPattern('x.com/elonmusk', 'https://x.com/jack'), isFalse);
    });

    test('supports custom PatternStrategy without modifying core matcher (OCP)', () {
      const matcher = RuleMatcher(
        strategies: [_PrefixRegexStrategy(), DomainPathStrategy()],
      );
      expect(
        matcher.matches(r're:^pan\.quark\.cn/s/[a-z0-9]+$', 'https://pan.quark.cn/s/abc123'),
        isTrue,
      );
      expect(
        matcher.matches('github.com', 'https://gist.github.com/u/1'),
        isTrue,
      );
    });
  });

  test('rule json roundtrip', () {
    final rules = [
      Rule(id: '1', pattern: 'github.com', browserId: 'com.android.chrome'),
    ];
    final back = Rule.listFromJson(Rule.listToJson(rules));
    expect(back.single.pattern, 'github.com');
    expect(back.single.browserId, 'com.android.chrome');
    expect(back.single.enabled, isTrue);
  });

  test('extractUrl finds links in shared text', () {
    expect(
      extractUrl('看看这个 https://example.com/a?b=1 很有意思'),
      'https://example.com/a?b=1',
    );
    expect(extractUrl('example.com'), 'https://example.com');
  });
}
