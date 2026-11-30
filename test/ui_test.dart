import 'dart:async';

import 'package:browser_router/main.dart';
import 'package:browser_router/src/core/gateway/router_gateway.dart';
import 'package:browser_router/src/core/routing/pattern_utils.dart';
import 'package:browser_router/src/models/models.dart';
import 'package:browser_router/src/ui/features/chooser/chooser_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pure in-memory fake implementing [RouterGateway] — no platform channel mocking needed.
class FakeRouterGateway implements RouterGateway {
  FakeRouterGateway({
    this.platformName = 'android',
    List<Rule>? initialRules,
  }) : storedRules = initialRules ??
            [
              Rule(
                id: 'r1',
                pattern: 'github.com',
                browserId: 'com.android.chrome',
                browserName: 'Chrome',
              ),
            ];

  String platformName;
  List<Rule> storedRules;
  List<CustomBrowser> storedCustom = [];
  bool autoPrompt = true;
  String? fallbackId;
  final List<(String?, String)> opened = [];
  final _incoming = StreamController<String>.broadcast();

  @override
  Stream<String> get incomingUrls => _incoming.stream;

  @override
  Future<PlatformInfo> platformInfo() async => PlatformInfo(
        platform: platformName,
        isDefaultBrowser: platformName == 'android' ? true : null,
        supportsCustomBrowsers: platformName == 'ios',
      );

  @override
  Future<String?> pendingUrl() async => null;

  @override
  Future<List<BrowserInfo>> browsers({String? url}) async => [
        BrowserInfo(
          id: 'com.android.chrome',
          name: 'Chrome',
          kind: BrowserKind.browser,
        ),
        BrowserInfo(
          id: 'org.mozilla.firefox',
          name: 'Firefox',
          kind: BrowserKind.browser,
        ),
        BrowserInfo(
          id: 'browser_router:self',
          name: '内置解析跳转',
          kind: BrowserKind.builtin,
        ),
      ];

  @override
  Future<List<Rule>> rules() async => List.of(storedRules);

  @override
  Future<void> saveRules(List<Rule> rules) async {
    storedRules = List.of(rules);
  }

  @override
  Future<Rule?> matchRule(String url) async {
    final matched = storedRules
        .where((r) => r.enabled && matchesPattern(r.pattern, url))
        .toList()
      ..sort((a, b) => b.pattern.length.compareTo(a.pattern.length));
    return matched.isEmpty ? null : matched.first;
  }

  @override
  Future<List<CustomBrowser>> customBrowsers() async => List.of(storedCustom);

  @override
  Future<void> saveCustomBrowsers(List<CustomBrowser> list) async {
    storedCustom = List.of(list);
  }

  @override
  Future<bool> autoPromptAfterResolve() async => autoPrompt;

  @override
  Future<void> setAutoPromptAfterResolve(bool value) async {
    autoPrompt = value;
  }

  @override
  Future<String?> fallbackBrowserId() async => fallbackId;

  @override
  Future<void> setFallbackBrowserId(String? browserId) async {
    fallbackId = browserId;
  }

  @override
  Future<bool> openUrl(String? url, String browserId) async {
    opened.add((url, browserId));
    return true;
  }

  @override
  Future<void> openDefaultBrowserSettings() async {}

  @override
  Future<void> close() async {}
}

void main() {
  testWidgets('HomePage displays rules, tests a link, and adds a rule',
      (tester) async {
    final gateway = FakeRouterGateway();
    await tester.pumpWidget(BrowserRouterApp(gateway: gateway));
    await tester.pumpAndSettle();

    expect(find.text('github.com'), findsOneWidget);

    await tester.enterText(
      find.byType(TextField).first,
      'https://gist.github.com/user/123',
    );
    await tester.tap(find.text('测试规则'));
    await tester.pumpAndSettle();
    expect(find.textContaining('匹配「github.com」→ Chrome'), findsOneWidget);

    await tester.tap(find.text('添加规则'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'https://www.x.com/home');
    await tester.pump();
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    expect(find.text('x.com/home'), findsOneWidget);
    expect(gateway.storedRules.any((r) => r.pattern == 'x.com/home'), isTrue);
  });

  testWidgets('ChooserSheet remembers choice and launches selected browser',
      (tester) async {
    final gateway = FakeRouterGateway();
    var doneCalled = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ChooserSheet(
            gateway: gateway,
            url: 'https://mp.weixin.qq.com/s/abc',
            onDone: () => doneCalled = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Chrome'), findsOneWidget);
    expect(find.text('Firefox'), findsOneWidget);
    expect(find.text('内置解析跳转'), findsOneWidget);

    await tester.tap(find.text('记住选择'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('qq.com'));
    await tester.pump();

    await tester.tap(find.text('Firefox'));
    await tester.pumpAndSettle();

    expect(doneCalled, isTrue);
    expect(gateway.opened, hasLength(1));
    expect(gateway.opened.single.$2, 'org.mozilla.firefox');
    expect(
      gateway.storedRules.any(
        (r) => r.pattern == 'qq.com' && r.browserId == 'org.mozilla.firefox',
      ),
      isTrue,
    );
  });

  testWidgets('BrowsersTab and SettingsTab render and persist preferences',
      (tester) async {
    final gateway = FakeRouterGateway(platformName: 'ios');
    await tester.pumpWidget(BrowserRouterApp(gateway: gateway));
    await tester.pumpAndSettle();

    await tester.tap(find.text('浏览器'));
    await tester.pumpAndSettle();
    expect(find.text('自定义浏览器'), findsOneWidget);
    expect(find.text('Chrome'), findsOneWidget);

    await tester.tap(find.text('设置'));
    await tester.pumpAndSettle();
    expect(find.text('打开系统设置'), findsOneWidget);

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(gateway.autoPrompt, isFalse);

    // Pick a fallback real browser (builtin resolver must not appear as an option)
    await tester.tap(find.text('兜底浏览器'));
    await tester.pumpAndSettle();
    expect(find.text('选择兜底浏览器'), findsOneWidget);
    expect(find.text('内置解析跳转'), findsNothing);
    await tester.tap(find.text('Chrome').last);
    await tester.pumpAndSettle();
    expect(gateway.fallbackId, 'com.android.chrome');

    await tester.scrollUntilVisible(
      find.text('导出规则'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('导出规则'), findsOneWidget);
  });
}
