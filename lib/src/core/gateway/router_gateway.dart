import '../../models/models.dart';

/// Abstract boundary between Flutter UI/state and the host platform.
///
/// Depending on this interface (instead of a concrete MethodChannel singleton)
/// keeps the UI decoupled, testable with in-memory fakes, and open to future
/// platform implementations (e.g. desktop or web preview).
abstract class RouterGateway {
  /// Links that arrive while the app is running and require user selection.
  Stream<String> get incomingUrls;

  Future<PlatformInfo> platformInfo();

  /// Returns the link that launched the chooser (if any) and signals readiness.
  Future<String?> pendingUrl();

  Future<List<BrowserInfo>> browsers({String? url});

  Future<List<Rule>> rules();

  Future<void> saveRules(List<Rule> rules);

  Future<Rule?> matchRule(String url);

  Future<List<CustomBrowser>> customBrowsers();

  Future<void> saveCustomBrowsers(List<CustomBrowser> list);

  Future<bool> autoPromptAfterResolve();

  Future<void> setAutoPromptAfterResolve(bool value);

  Future<String?> fallbackBrowserId();

  Future<void> setFallbackBrowserId(String? browserId);

  Future<bool> openUrl(String? url, String browserId);

  Future<void> openDefaultBrowserSettings();

  /// Android: finishes the transparent chooser activity. iOS: clears pending URL.
  Future<void> close();
}
