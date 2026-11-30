import 'dart:async';

import 'package:flutter/services.dart';

import '../../models/models.dart';
import 'router_gateway.dart';

/// Default [RouterGateway] backed by the `browser_router/core` MethodChannel.
/// Native counterparts: `RouterChannel.kt` (Android) and `RouterPlugin.swift` (iOS).
class MethodChannelRouterGateway implements RouterGateway {
  MethodChannelRouterGateway({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('browser_router/core') {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onUrl' && call.arguments is String) {
        _urls.add(call.arguments as String);
      }
      return null;
    });
  }

  final MethodChannel _channel;
  final _urls = StreamController<String>.broadcast();

  @override
  Stream<String> get incomingUrls => _urls.stream;

  @override
  Future<PlatformInfo> platformInfo() async {
    final m =
        await _channel.invokeMapMethod<String, dynamic>('getPlatformInfo') ?? {};
    return PlatformInfo(
      platform: m['platform'] as String? ?? 'unknown',
      isDefaultBrowser: m['isDefaultBrowser'] as bool?,
      supportsCustomBrowsers: m['supportsCustomBrowsers'] as bool? ?? false,
    );
  }

  @override
  Future<String?> pendingUrl() =>
      _channel.invokeMethod<String>('getPendingUrl');

  @override
  Future<List<BrowserInfo>> browsers({String? url}) async {
    final list = await _channel.invokeListMethod<Map<dynamic, dynamic>>(
            'getBrowsers', {'url': url}) ??
        [];
    return list.map(BrowserInfo.fromMap).toList();
  }

  @override
  Future<List<Rule>> rules() async =>
      Rule.listFromJson(await _channel.invokeMethod<String>('getRules'));

  @override
  Future<void> saveRules(List<Rule> rules) =>
      _channel.invokeMethod('saveRules', {'json': Rule.listToJson(rules)});

  @override
  Future<Rule?> matchRule(String url) async {
    final json =
        await _channel.invokeMethod<String>('matchRule', {'url': url});
    if (json == null) return null;
    final list = Rule.listFromJson('[$json]');
    return list.isEmpty ? null : list.first;
  }

  @override
  Future<List<CustomBrowser>> customBrowsers() async =>
      CustomBrowser.listFromJson(
          await _channel.invokeMethod<String>('getCustomBrowsers'));

  @override
  Future<void> saveCustomBrowsers(List<CustomBrowser> list) =>
      _channel.invokeMethod(
          'saveCustomBrowsers', {'json': CustomBrowser.listToJson(list)});

  @override
  Future<bool> autoPromptAfterResolve() async =>
      await _channel.invokeMethod<bool>('getAutoPromptAfterResolve') ?? true;

  @override
  Future<void> setAutoPromptAfterResolve(bool value) =>
      _channel.invokeMethod('setAutoPromptAfterResolve', {'value': value});

  @override
  Future<String?> fallbackBrowserId() =>
      _channel.invokeMethod<String>('getFallbackBrowserId');

  @override
  Future<void> setFallbackBrowserId(String? browserId) =>
      _channel.invokeMethod('setFallbackBrowserId', {'browserId': browserId});

  @override
  Future<bool> openUrl(String? url, String browserId) async =>
      await _channel
          .invokeMethod<bool>('openUrl', {'url': url, 'browserId': browserId}) ??
      false;

  @override
  Future<void> openDefaultBrowserSettings() =>
      _channel.invokeMethod('openDefaultBrowserSettings');

  @override
  Future<void> close() => _channel.invokeMethod('close');
}
