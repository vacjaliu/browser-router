import UIKit

/// A browser that Browser Router can hand a link to on iOS.
///
/// iOS doesn't let apps enumerate other installed apps, so we probe a list of
/// well-known URL schemes with `canOpenURL` (each scheme must be declared in
/// `LSApplicationQueriesSchemes` in Info.plist). Anything else can be added by
/// the user as a *custom browser* with a URL template.
///
/// Template placeholders:
///   {url}          full URL                       https://example.com/a?b=1
///   {url_encoded}  percent-encoded full URL       https%3A%2F%2Fexample.com%2Fa%3Fb%3D1
///   {url_noscheme} URL without "scheme://"        example.com/a?b=1
struct BrowserDef {
  let id: String
  let name: String
  /// Scheme probed with canOpenURL; nil = always available.
  let probeScheme: String?
  let httpsTemplate: String
  let httpTemplate: String
  var isCustom = false

  init(id: String, name: String, probe: String?, https: String, http: String? = nil, isCustom: Bool = false) {
    self.id = id
    self.name = name
    self.probeScheme = probe
    self.httpsTemplate = https
    self.httpTemplate = http ?? https
    self.isCustom = isCustom
  }

  var isInstalled: Bool {
    guard let scheme = probeScheme, let probe = URL(string: "\(scheme)://") else { return true }
    return UIApplication.shared.canOpenURL(probe)
  }

  func targetURL(for url: URL) -> URL? {
    let template = url.scheme?.lowercased() == "http" ? httpTemplate : httpsTemplate
    return BrowserDef.expand(template, url: url)
  }

  static func expand(_ template: String, url: URL) -> URL? {
    let full = url.absoluteString
    var noScheme = full
    if let range = full.range(of: "://") { noScheme = String(full[range.upperBound...]) }
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-._~")
    let encoded = full.addingPercentEncoding(withAllowedCharacters: allowed) ?? full
    let result = template
      .replacingOccurrences(of: "{url_encoded}", with: encoded)
      .replacingOccurrences(of: "{url_noscheme}", with: noScheme)
      .replacingOccurrences(of: "{url}", with: full)
    return URL(string: result)
  }
}

enum BrowserCatalog {
  static let builtinId = RuleStore.selfBrowserId

  static func isBuiltin(_ id: String) -> Bool {
    id == builtinId || id == "builtin"
  }

  /// Well-known browsers. Keep LSApplicationQueriesSchemes in Info.plist in sync with `probe`.
  static let known: [BrowserDef] = [
    // iOS 17+: x-safari-https:// always opens Safari, even when another app is the default browser.
    BrowserDef(id: "safari", name: "Safari", probe: "x-safari-https",
               https: "x-safari-{url}"),
    BrowserDef(id: "chrome", name: "Chrome", probe: "googlechromes",
               https: "googlechromes://{url_noscheme}", http: "googlechrome://{url_noscheme}"),
    BrowserDef(id: "edge", name: "Edge", probe: "microsoft-edge-https",
               https: "microsoft-edge-https://{url_noscheme}", http: "microsoft-edge-http://{url_noscheme}"),
    BrowserDef(id: "firefox", name: "Firefox", probe: "firefox",
               https: "firefox://open-url?url={url_encoded}"),
    BrowserDef(id: "firefox-focus", name: "Firefox Focus", probe: "firefox-focus",
               https: "firefox-focus://open-url?url={url_encoded}"),
    BrowserDef(id: "brave", name: "Brave", probe: "brave",
               https: "brave://open-url?url={url_encoded}"),
    BrowserDef(id: "duckduckgo", name: "DuckDuckGo", probe: "ddgQuickLink",
               https: "ddgQuickLink://{url}"),
    BrowserDef(id: "opera", name: "Opera", probe: "touch-https",
               https: "touch-https://{url_noscheme}", http: "touch-http://{url_noscheme}"),
    BrowserDef(id: "yandex", name: "Yandex", probe: "yandexbrowser-open-url",
               https: "yandexbrowser-open-url://{url_encoded}"),
    BrowserDef(id: "qq", name: "QQ浏览器", probe: "mttbrowser",
               https: "mttbrowser://url={url_noscheme}"),
    BrowserDef(id: "uc", name: "UC浏览器", probe: "ucbrowser",
               https: "ucbrowser://{url}"),
  ]

  static func custom() -> [BrowserDef] {
    RuleStore.shared.customBrowsers().compactMap { dict in
      guard let id = dict["id"] as? String,
            let name = dict["name"] as? String,
            let template = dict["template"] as? String else { return nil }
      return BrowserDef(id: id, name: name, probe: nil, https: template, isCustom: true)
    }
  }

  static func find(_ id: String) -> BrowserDef? {
    (known + custom()).first { $0.id == id }
  }

  /// Installed browsers + custom ones + the built-in viewer, as maps for Dart.
  static func listForDart() -> [[String: Any?]] {
    var out: [[String: Any?]] = []
    for b in known where b.isInstalled {
      out.append(["id": b.id, "name": b.name, "kind": "browser", "icon": nil,
                  "isSystemDefault": false, "isCustom": false])
    }
    for b in custom() {
      out.append(["id": b.id, "name": b.name, "kind": "browser", "icon": nil,
                  "isSystemDefault": false, "isCustom": true, "template": b.httpsTemplate])
    }
    out.append(["id": builtinId, "name": "内置解析跳转", "kind": "builtin", "icon": nil,
                "isSystemDefault": false, "isCustom": false])
    return out
  }
}
