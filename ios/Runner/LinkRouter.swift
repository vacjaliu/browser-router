import Foundation

/// Outcome of evaluating [RuleStore] for an incoming or redirected URL.
enum RouteDecision {
  case openBuiltin
  case openExternal(URL)
  case unmatched
}

/// Pure routing decision helper shared by `RouterPlugin` and `InAppBrowserViewController`.
enum LinkRouter {
  static func decide(for url: URL, allowSelf: Bool) -> RouteDecision {
    let scheme = url.scheme?.lowercased()
    guard scheme == "http" || scheme == "https" else { return .unmatched }
    guard let rule = RuleStore.shared.match(url),
          let id = rule["browserId"] as? String else {
      return .unmatched
    }
    if BrowserCatalog.isBuiltin(id) {
      return allowSelf ? .openBuiltin : .unmatched
    }
    guard let def = BrowserCatalog.find(id),
          def.isInstalled,
          let target = def.targetURL(for: url) else {
      return .unmatched
    }
    return .openExternal(target)
  }

  static func matchesSelfRule(for url: URL) -> Bool {
    guard let rule = RuleStore.shared.match(url),
          let id = rule["browserId"] as? String else { return false }
    return BrowserCatalog.isBuiltin(id)
  }
}
