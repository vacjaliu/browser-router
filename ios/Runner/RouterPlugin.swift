import Flutter
import UIKit

/// Native side of Browser Router on iOS.
///
/// * Receives http/https links (as the default browser) and `browserrouter://open?url=…` links.
/// * If a domain rule matches, forwards the link right away.
/// * Otherwise hands the link to Dart (`onUrl`) which shows the chooser sheet.
final class RouterPlugin: NSObject, FlutterPlugin, FlutterSceneLifeCycleDelegate {
  static let channelName = "browser_router/core"

  private let channel: FlutterMethodChannel
  private var pendingUrl: String?
  private var dartReady = false
  private weak var windowScene: UIWindowScene?

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    let instance = RouterPlugin(channel: channel)
    registrar.addMethodCallDelegate(instance, channel: channel)
    registrar.addApplicationDelegate(instance)
    registrar.addSceneDelegate(instance)
  }

  // MARK: - Incoming links

  func scene(_ scene: UIScene, willConnectTo session: UISceneSession,
             options connectionOptions: UIScene.ConnectionOptions?) -> Bool {
    windowScene = scene as? UIWindowScene
    guard let url = connectionOptions?.urlContexts.first?.url else { return false }
    // Let the first frame render before we jump to another app.
    DispatchQueue.main.async { self.handleIncoming(url) }
    return true
  }

  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    windowScene = scene as? UIWindowScene
    guard let url = URLContexts.first?.url else { return false }
    handleIncoming(url)
    return true
  }

  func application(_ application: UIApplication, open url: URL,
                   options: [UIApplication.OpenURLOptionsKey: Any] = [:]) -> Bool {
    handleIncoming(url)
    return true
  }

  private func handleIncoming(_ incoming: URL) {
    guard let url = normalize(incoming) else { return }

    switch LinkRouter.decide(for: url, allowSelf: true, useFallback: true) {
    case .openBuiltin:
      presentBuiltin(url)
    case .openExternal(let target):
      UIApplication.shared.open(target, options: [:]) { ok in
        if !ok { self.showChooser(url) }
      }
    case .unmatched:
      showChooser(url)
    }
  }

  /// Accepts http(s) links and `browserrouter://open?url=<encoded>` (handy for Shortcuts).
  private func normalize(_ url: URL) -> URL? {
    switch url.scheme?.lowercased() {
    case "http", "https":
      return url
    case "browserrouter":
      let inner = URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?.first { $0.name == "url" }?.value
      guard let s = inner, let u = URL(string: s), u.scheme == "http" || u.scheme == "https" else { return nil }
      return u
    default:
      return nil
    }
  }

  private func showChooser(_ url: URL) {
    pendingUrl = url.absoluteString
    if dartReady {
      channel.invokeMethod("onUrl", arguments: url.absoluteString)
    }
  }

  // MARK: - Dart API

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "getPlatformInfo":
      result(["platform": "ios", "isDefaultBrowser": nil, "supportsCustomBrowsers": true])
    case "getPendingUrl":
      dartReady = true
      result(pendingUrl)
    case "getBrowsers":
      result(BrowserCatalog.listForDart())
    case "getRules":
      result(RuleStore.shared.rulesJson)
    case "saveRules":
      RuleStore.shared.rulesJson = args["json"] as? String ?? "[]"
      result(true)
    case "matchRule":
      guard let s = args["url"] as? String, let url = URL(string: s),
            let rule = RuleStore.shared.match(url),
            let data = try? JSONSerialization.data(withJSONObject: rule)
      else { result(nil); return }
      result(String(data: data, encoding: .utf8))
    case "getCustomBrowsers":
      result(RuleStore.shared.customBrowsersJson)
    case "saveCustomBrowsers":
      RuleStore.shared.customBrowsersJson = args["json"] as? String ?? "[]"
      result(true)
    case "getAutoPromptAfterResolve":
      result(RuleStore.shared.autoPromptAfterResolve)
    case "setAutoPromptAfterResolve":
      RuleStore.shared.autoPromptAfterResolve = args["value"] as? Bool ?? true
      result(true)
    case "getFallbackBrowserId":
      result(RuleStore.shared.fallbackBrowserId)
    case "setFallbackBrowserId":
      RuleStore.shared.fallbackBrowserId = args["browserId"] as? String
      result(true)
    case "openUrl":
      let id = args["browserId"] as? String ?? ""
      let url = (args["url"] as? String).flatMap { URL(string: $0) }
      open(url, with: id, result: result)
    case "openDefaultBrowserSettings":
      if let url = URL(string: UIApplication.openSettingsURLString) {
        UIApplication.shared.open(url)
      }
      result(true)
    case "close":
      pendingUrl = nil
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func open(_ url: URL?, with id: String, result: @escaping FlutterResult) {
    if BrowserCatalog.isBuiltin(id) {
      presentBuiltin(url)
      result(true)
      return
    }
    guard let url = url, let def = BrowserCatalog.find(id), let target = def.targetURL(for: url) else {
      result(false)
      return
    }
    UIApplication.shared.open(target, options: [:]) { ok in result(ok) }
  }

  private func presentBuiltin(_ url: URL?) {
    guard let root = rootViewController() else { return }
    var top = root
    while let presented = top.presentedViewController { top = presented }
    if let browser = top as? InAppBrowserViewController, let url = url {
      browser.load(url)
      return
    }
    let vc = InAppBrowserViewController(url: url) { [weak self] resolvedUrl in
      self?.showChooser(resolvedUrl)
    }
    top.present(vc, animated: true)
  }

  private func rootViewController() -> UIViewController? {
    let scene = windowScene ?? UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }.first
    return scene?.windows.first { $0.isKeyWindow }?.rootViewController
      ?? scene?.windows.first?.rootViewController
  }
}
