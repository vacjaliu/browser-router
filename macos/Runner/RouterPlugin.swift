import Cocoa
import FlutterMacOS

/// macOS bridge for `browser_router/core`.
/// Handles incoming http/https links, rule matching, short-link redirect resolution,
/// fallback browser routing, and browser chooser activation.
final class RouterPlugin: NSObject, FlutterPlugin {
  static let channelName = "browser_router/core"
  static var shared: RouterPlugin?

  private let channel: FlutterMethodChannel
  private var pendingUrl: String?
  private var dartReady = false
  private var windowShownForChooser = false
  private var activeResolvers: [RedirectResolver] = []

  init(channel: FlutterMethodChannel) {
    self.channel = channel
  }

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger)
    let instance = RouterPlugin(channel: channel)
    shared = instance
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  // MARK: - Incoming URL routing

  func handleIncomingURL(_ incoming: URL) {
    guard let url = normalize(incoming) else { return }

    if let rule = RuleStore.shared.match(url),
       let id = rule["browserId"] as? String {
      if id == RuleStore.selfBrowserId {
        resolveAndRoute(url)
        return
      }
      if BrowserResolver.shared.isAvailable(id) {
        BrowserResolver.shared.open(url: url, with: id) { ok in
          if ok {
            self.hideWindowAfterRoute()
          } else {
            self.showChooser(url)
          }
        }
        return
      }
    }

    if let fallback = RuleStore.shared.fallbackBrowserId,
       BrowserResolver.shared.isAvailable(fallback) {
      BrowserResolver.shared.open(url: url, with: fallback) { ok in
        if ok {
          self.hideWindowAfterRoute()
        } else {
          self.showChooser(url)
        }
      }
      return
    }

    showChooser(url)
  }

  private func resolveAndRoute(_ initialURL: URL) {
    let initialHost = normalizeHost(initialURL.host)
    let resolver = RedirectResolver()
    activeResolvers.append(resolver)

    resolver.resolve(
      initialURL: initialURL,
      onHop: { [weak self] hopURL in
        guard let self = self else { return .stop }
        if let rule = RuleStore.shared.match(hopURL),
           let id = rule["browserId"] as? String {
          if id == RuleStore.selfBrowserId {
            return .continue
          }
          if BrowserResolver.shared.isAvailable(id) {
            BrowserResolver.shared.open(url: hopURL, with: id) { ok in
              if ok {
                self.hideWindowAfterRoute()
              } else {
                self.showChooser(hopURL)
              }
            }
            self.removeResolver(resolver)
            return .routed
          }
        }
        let hopHost = self.normalizeHost(hopURL.host)
        return hopHost == initialHost ? .continue : .stop
      },
      completion: { [weak self] result in
        guard let self = self else { return }
        self.removeResolver(resolver)
        let finalURL = result.finalURL
        if let fallback = RuleStore.shared.fallbackBrowserId,
           BrowserResolver.shared.isAvailable(fallback) {
          BrowserResolver.shared.open(url: finalURL, with: fallback) { ok in
            if ok {
              self.hideWindowAfterRoute()
            } else {
              self.showChooser(finalURL)
            }
          }
          return
        }
        self.showChooser(finalURL)
      }
    )
  }

  private func removeResolver(_ resolver: RedirectResolver) {
    activeResolvers.removeAll { $0 === resolver }
  }

  private func normalize(_ url: URL) -> URL? {
    switch url.scheme?.lowercased() {
    case "http", "https":
      return url
    case "browserrouter":
      let inner = URLComponents(url: url, resolvingAgainstBaseURL: false)?
        .queryItems?.first { $0.name == "url" }?.value
      guard let s = inner, let u = URL(string: s),
            u.scheme == "http" || u.scheme == "https" else { return nil }
      return u
    default:
      return nil
    }
  }

  private func normalizeHost(_ host: String?) -> String? {
    guard var h = host?.lowercased(), !h.isEmpty else { return nil }
    if h.hasPrefix("www.") { h.removeFirst(4) }
    return h
  }

  private func hideWindowAfterRoute() {
    DispatchQueue.main.async {
      for win in NSApp.windows {
        win.orderOut(nil)
      }
    }
  }

  private func showChooser(_ url: URL) {
    pendingUrl = url.absoluteString
    DispatchQueue.main.async {
      let launchedByURL = (NSApp.delegate as? AppDelegate)?.launchedByURL ?? false
      let wasUserWindow = !launchedByURL && NSApp.windows.contains { $0.isVisible }
      self.windowShownForChooser = !wasUserWindow
      NSApp.activate(ignoringOtherApps: true)
      if let win = NSApp.windows.first {
        win.makeKeyAndOrderFront(nil)
      }
      if self.dartReady {
        self.channel.invokeMethod("onUrl", arguments: url.absoluteString)
      }
    }
  }

  // MARK: - MethodChannel handler

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "getPlatformInfo":
      result([
        "platform": "macos",
        "isDefaultBrowser": BrowserResolver.shared.isDefaultBrowser(),
        "supportsCustomBrowsers": true,
      ])
    case "getPendingUrl":
      dartReady = true
      result(pendingUrl)
    case "getBrowsers":
      result(BrowserResolver.shared.listForDart())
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
      guard let s = args["url"] as? String, let url = URL(string: s) else {
        result(false)
        return
      }
      if id == RuleStore.selfBrowserId {
        resolveAndRoute(url)
        result(true)
        return
      }
      BrowserResolver.shared.open(url: url, with: id) { ok in result(ok) }
    case "openDefaultBrowserSettings":
      BrowserResolver.shared.requestDefaultBrowser()
      result(true)
    case "close":
      pendingUrl = nil
      if windowShownForChooser {
        windowShownForChooser = false
        hideWindowAfterRoute()
      }
      result(true)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
