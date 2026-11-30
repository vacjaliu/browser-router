import Foundation

/// Persists domain rules and user-defined (custom URL-scheme) browsers.
/// Pattern syntax is identical to Android's RuleStore.kt:
///   example.com / *.example.com -> domain + all subdomains
///   news.*.com                  -> glob on host
///   example.com/path            -> host rule + path prefix
/// Longest matching pattern wins.
final class RuleStore {
  static let shared = RuleStore()
  static let selfBrowserId = "browser_router:self"

  private let defaults = UserDefaults.standard
  private let rulesKey = "rules"
  private let customBrowsersKey = "customBrowsers"
  private let autoPromptKey = "auto_prompt_after_resolve"
  private let fallbackBrowserKey = "fallback_browser_id"

  var rulesJson: String {
    get { defaults.string(forKey: rulesKey) ?? "[]" }
    set { defaults.set(newValue, forKey: rulesKey) }
  }

  var customBrowsersJson: String {
    get { defaults.string(forKey: customBrowsersKey) ?? "[]" }
    set { defaults.set(newValue, forKey: customBrowsersKey) }
  }

  var autoPromptAfterResolve: Bool {
    get {
      if defaults.object(forKey: autoPromptKey) == nil { return true }
      return defaults.bool(forKey: autoPromptKey)
    }
    set { defaults.set(newValue, forKey: autoPromptKey) }
  }

  /// Optional real browser ID used when no domain rule matches. Nil = show chooser.
  var fallbackBrowserId: String? {
    get {
      guard let raw = defaults.string(forKey: fallbackBrowserKey),
            !raw.isEmpty,
            !BrowserCatalog.isBuiltin(raw) else { return nil }
      return raw
    }
    set {
      if let v = newValue, !v.isEmpty, !BrowserCatalog.isBuiltin(v) {
        defaults.set(v, forKey: fallbackBrowserKey)
      } else {
        defaults.removeObject(forKey: fallbackBrowserKey)
      }
    }
  }

  func rules() -> [[String: Any]] {
    guard let data = rulesJson.data(using: .utf8),
          let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else { return [] }
    return arr
  }

  func customBrowsers() -> [[String: Any]] {
    guard let data = customBrowsersJson.data(using: .utf8),
          let arr = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]
    else { return [] }
    return arr
  }

  func match(_ url: URL) -> [String: Any]? {
    guard let host = url.host?.lowercased() else { return nil }
    let encodedPath = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedPath ?? ""
    let path = encodedPath.isEmpty ? "/" : encodedPath
    return rules()
      .filter { ($0["enabled"] as? Bool) ?? true }
      .filter { RuleStore.matches(pattern: ($0["pattern"] as? String) ?? "", host: host, path: path) }
      .max { (($0["pattern"] as? String) ?? "").count < (($1["pattern"] as? String) ?? "").count }
  }

  static func matches(pattern raw: String, host: String, path: String) -> Bool {
    let pattern = raw.trimmingCharacters(in: .whitespaces).lowercased()
    if pattern.isEmpty { return false }
    let hostPat: String
    let pathPat: String
    if let slash = pattern.firstIndex(of: "/") {
      hostPat = String(pattern[..<slash])
      pathPat = String(pattern[slash...])
    } else {
      hostPat = pattern
      pathPat = ""
    }

    let hostOk: Bool
    if hostPat.hasPrefix("*."), !hostPat.dropFirst(2).contains("*") {
      hostOk = domainMatch(String(hostPat.dropFirst(2)), host)
    } else if hostPat.contains("*") {
      let regex = "^" + hostPat.components(separatedBy: "*")
        .map { NSRegularExpression.escapedPattern(for: $0) }
        .joined(separator: ".*") + "$"
      hostOk = host.range(of: regex, options: .regularExpression) != nil
    } else {
      hostOk = domainMatch(hostPat, host)
    }
    if !hostOk { return false }
    if pathPat.isEmpty || pathPat == "/" { return true }
    return path.lowercased().hasPrefix(pathPat)
  }

  private static func domainMatch(_ base: String, _ host: String) -> Bool {
    host == base || host.hasSuffix("." + base)
  }
}
