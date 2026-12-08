import 'dart:convert';
import 'dart:typed_data';

/// A domain rule: links matching [pattern] open directly in [browserId].
class Rule {
  Rule({
    required this.id,
    required this.pattern,
    required this.browserId,
    this.browserName,
    this.enabled = true,
  });

  final String id;
  String pattern;
  String browserId;

  /// Cached display name, so rules stay readable if the browser is uninstalled.
  String? browserName;
  bool enabled;

  factory Rule.fromJson(Map<String, dynamic> j) => Rule(
        id: j['id'] as String? ?? newId(),
        pattern: j['pattern'] as String? ?? '',
        browserId: j['browserId'] as String? ?? '',
        browserName: j['browserName'] as String?,
        enabled: j['enabled'] as bool? ?? true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'pattern': pattern,
        'browserId': browserId,
        if (browserName != null) 'browserName': browserName,
        'enabled': enabled,
      };

  static List<Rule> listFromJson(String? json) {
    if (json == null || json.isEmpty) return [];
    final decoded = jsonDecode(json);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((m) => Rule.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  static String listToJson(List<Rule> rules) =>
      jsonEncode(rules.map((r) => r.toJson()).toList());
}

enum BrowserKind { browser, app, builtin }

/// A target that can open a link (installed browser, link-handling app, custom
/// URL-scheme browser on iOS, or the built-in viewer on iOS).
class BrowserInfo {
  BrowserInfo({
    required this.id,
    required this.name,
    required this.kind,
    this.icon,
    this.isSystemDefault = false,
    this.isCustom = false,
    this.template,
  });

  final String id;
  final String name;
  final BrowserKind kind;
  final Uint8List? icon;
  final bool isSystemDefault;
  final bool isCustom;
  final String? template;

  factory BrowserInfo.fromMap(Map<dynamic, dynamic> m) => BrowserInfo(
        id: m['id'] as String,
        name: m['name'] as String? ?? m['id'] as String,
        kind: switch (m['kind']) {
          'app' => BrowserKind.app,
          'builtin' => BrowserKind.builtin,
          _ => BrowserKind.browser,
        },
        icon: m['icon'] as Uint8List?,
        isSystemDefault: m['isSystemDefault'] as bool? ?? false,
        isCustom: m['isCustom'] as bool? ?? false,
        template: m['template'] as String?,
      );
}

/// iOS only: a browser the user registers by URL template, e.g. `quark://{url}`.
class CustomBrowser {
  CustomBrowser({required this.id, required this.name, required this.template});

  final String id;
  String name;
  String template;

  factory CustomBrowser.fromJson(Map<String, dynamic> j) => CustomBrowser(
        id: j['id'] as String? ?? 'custom:${newId()}',
        name: j['name'] as String? ?? '',
        template: j['template'] as String? ?? '',
      );

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'template': template};

  static List<CustomBrowser> listFromJson(String? json) {
    if (json == null || json.isEmpty) return [];
    final decoded = jsonDecode(json);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((m) => CustomBrowser.fromJson(Map<String, dynamic>.from(m)))
        .toList();
  }

  static String listToJson(List<CustomBrowser> list) =>
      jsonEncode(list.map((b) => b.toJson()).toList());
}

class PlatformInfo {
  PlatformInfo({
    required this.platform,
    this.isDefaultBrowser,
    this.supportsCustomBrowsers = false,
  });

  final String platform;

  /// null = unknown (iOS doesn't expose this reliably).
  final bool? isDefaultBrowser;
  final bool supportsCustomBrowsers;

  bool get isIOS => platform == 'ios';
  bool get isMacOS => platform == 'macos';
}

String newId() => DateTime.now().microsecondsSinceEpoch.toRadixString(36);
