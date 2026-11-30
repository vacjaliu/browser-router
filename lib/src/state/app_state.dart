import 'package:flutter/foundation.dart';

import '../core/gateway/router_gateway.dart';
import '../models/models.dart';

/// App-wide state for the settings & rule management UI.
class AppState extends ChangeNotifier {
  AppState({required this.gateway});

  final RouterGateway gateway;

  PlatformInfo? info;
  List<BrowserInfo> browsers = [];
  List<Rule> rules = [];
  List<CustomBrowser> customBrowsers = [];
  bool autoPromptAfterResolve = true;
  bool loading = true;

  Future<void> load() async {
    final results = await Future.wait([
      gateway.platformInfo(),
      gateway.browsers(),
      gateway.rules(),
      gateway.customBrowsers(),
      gateway.autoPromptAfterResolve(),
    ]);
    info = results[0] as PlatformInfo;
    browsers = results[1] as List<BrowserInfo>;
    rules = results[2] as List<Rule>;
    customBrowsers = results[3] as List<CustomBrowser>;
    autoPromptAfterResolve = results[4] as bool;
    loading = false;
    notifyListeners();
  }

  /// Re-checks installed browsers, default status, and rules (e.g. after returning from Settings).
  Future<void> refresh() async {
    info = await gateway.platformInfo();
    browsers = await gateway.browsers();
    rules = await gateway.rules();
    notifyListeners();
  }

  Future<void> setAutoPromptAfterResolve(bool value) async {
    autoPromptAfterResolve = value;
    notifyListeners();
    await gateway.setAutoPromptAfterResolve(value);
  }

  BrowserInfo? browserById(String id) {
    for (final b in browsers) {
      if (b.id == id) return b;
    }
    return null;
  }

  String browserName(Rule r) =>
      browserById(r.browserId)?.name ?? r.browserName ?? r.browserId;

  Future<void> upsertRule(Rule rule) async {
    rule.browserName = browserById(rule.browserId)?.name ?? rule.browserName;
    final i = rules.indexWhere((r) => r.id == rule.id);
    rules.removeWhere((r) => r.id != rule.id && r.pattern == rule.pattern);
    if (i >= 0) {
      final j = rules.indexWhere((r) => r.id == rule.id);
      rules[j] = rule;
    } else {
      rules.insert(0, rule);
    }
    await _saveRules();
  }

  Future<void> deleteRule(Rule rule) async {
    rules.removeWhere((r) => r.id == rule.id);
    await _saveRules();
  }

  Future<void> insertRuleAt(int index, Rule rule) async {
    rules.insert(index.clamp(0, rules.length), rule);
    await _saveRules();
  }

  Future<void> setRuleEnabled(Rule rule, bool enabled) async {
    rule.enabled = enabled;
    await _saveRules();
  }

  Future<void> replaceRules(List<Rule> newRules) async {
    rules = newRules;
    await _saveRules();
  }

  Future<void> _saveRules() async {
    notifyListeners();
    await gateway.saveRules(rules);
  }

  Future<void> saveCustomBrowsers(List<CustomBrowser> list) async {
    customBrowsers = list;
    await gateway.saveCustomBrowsers(list);
    browsers = await gateway.browsers();
    notifyListeners();
  }
}
