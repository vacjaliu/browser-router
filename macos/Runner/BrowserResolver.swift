import Cocoa
import FlutterMacOS

/// Discovers installed macOS web browsers & fingerprint browsers, extracts icons,
/// and launches URLs via NSWorkspace, URL schemes, or custom CLI commands.
final class BrowserResolver {
  static let shared = BrowserResolver()
  static let genericURL = URL(string: "https://www.example.com/")!

  /// Keywords used to detect popular fingerprint/antidetect browsers installed in
  /// `/Applications` even if they don't register as a system `https` URL handler.
  private static let fingerprintKeywords = [
    "adspower", "bitbrowser", "比特浏览器", "hubstudio", "morelogin",
    "dolphin", "vmlogin", "incogniton", "gologin", "kameleo",
    "multilogin", "maskfog", "roxybrowser", "ixbrowser", "octo",
    "undetectable", "clonbrowser", "lalicat", "dicloak", "nstbrowser",
  ]

  private var iconCache: [String: FlutterStandardTypedData] = [:]

  private var selfBundleId: String {
    Bundle.main.bundleIdentifier ?? "com.joesin.browserRouter"
  }

  func isDefaultBrowser() -> Bool {
    guard let appURL = NSWorkspace.shared.urlForApplication(toOpen: Self.genericURL),
          let bundleId = Bundle(url: appURL)?.bundleIdentifier else {
      return false
    }
    return bundleId == selfBundleId
  }

  func defaultBrowserBundleId() -> String? {
    guard let appURL = NSWorkspace.shared.urlForApplication(toOpen: Self.genericURL) else {
      return nil
    }
    return Bundle(url: appURL)?.bundleIdentifier
  }

  func requestDefaultBrowser() {
    let appURL = Bundle.main.bundleURL
    if #available(macOS 12.0, *) {
      let ws = NSWorkspace.shared
      ws.setDefaultApplication(at: appURL, toOpenURLsWithScheme: "http") { _ in
        ws.setDefaultApplication(at: appURL, toOpenURLsWithScheme: "https") { err in
          if err != nil {
            DispatchQueue.main.async { self.openSystemDefaultBrowserSettings() }
          }
        }
      }
    } else {
      openSystemDefaultBrowserSettings()
    }
  }

  func openSystemDefaultBrowserSettings() {
    if let url = URL(string: "x-apple.systempreferences:com.apple.Desktop-Settings.extension") {
      NSWorkspace.shared.open(url)
    }
  }

  /// Returns all detected browsers, detected fingerprint browsers, user custom
  /// browsers/commands, and the built-in redirect resolver.
  func listForDart() -> [[String: Any?]] {
    let defaultId = defaultBrowserBundleId()
    var seen = Set<String>()
    var out: [[String: Any?]] = []

    // 1. All apps registered as system https handlers
    let handlers: [URL]
    if #available(macOS 12.0, *) {
      handlers = NSWorkspace.shared.urlsForApplications(toOpen: Self.genericURL)
    } else if let cf = LSCopyApplicationURLsForURL(Self.genericURL as CFURL, .all)?.takeRetainedValue() as? [URL] {
      handlers = cf
    } else {
      handlers = []
    }
    for appURL in handlers {
      guard let bundle = Bundle(url: appURL),
            let bundleId = bundle.bundleIdentifier,
            bundleId != selfBundleId,
            seen.insert(bundleId).inserted else { continue }
      let name = displayName(for: appURL, bundle: bundle)
      out.append([
        "id": bundleId,
        "name": name,
        "kind": "browser",
        "icon": iconData(for: appURL, key: bundleId),
        "isSystemDefault": bundleId == defaultId,
        "isCustom": false,
      ])
    }

    // 2. Scan /Applications & ~/Applications for installed fingerprint browsers
    for appURL in scanFingerprintApps() {
      guard let bundle = Bundle(url: appURL),
            let bundleId = bundle.bundleIdentifier,
            bundleId != selfBundleId,
            seen.insert(bundleId).inserted else { continue }
      let name = displayName(for: appURL, bundle: bundle)
      out.append([
        "id": bundleId,
        "name": name,
        "kind": "browser",
        "icon": iconData(for: appURL, key: bundleId),
        "isSystemDefault": false,
        "isCustom": false,
      ])
    }

    out.sort { (($0["name"] as? String) ?? "").lowercased() < (($1["name"] as? String) ?? "").lowercased() }

    // 3. User-defined custom browsers / fingerprint profiles / CLI templates
    for dict in RuleStore.shared.customBrowsers() {
      guard let id = dict["id"] as? String,
            let name = dict["name"] as? String,
            let template = dict["template"] as? String else { continue }
      var icon: FlutterStandardTypedData? = nil
      if template.hasPrefix("/"), template.hasSuffix(".app") {
        let appURL = URL(fileURLWithPath: template)
        if FileManager.default.fileExists(atPath: template) {
          icon = iconData(for: appURL, key: id)
        }
      }
      out.append([
        "id": id,
        "name": name,
        "kind": "browser",
        "icon": icon,
        "isSystemDefault": false,
        "isCustom": true,
        "template": template,
      ])
    }

    // 4. Built-in redirect resolver
    out.append([
      "id": RuleStore.selfBrowserId,
      "name": "内置解析跳转",
      "kind": "builtin",
      "icon": nil,
      "isSystemDefault": false,
      "isCustom": false,
    ])
    return out
  }

  func isAvailable(_ id: String) -> Bool {
    if id == RuleStore.selfBrowserId { return true }
    if customTemplate(for: id) != nil { return true }
    return NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) != nil
  }

  func open(url: URL, with id: String, completion: @escaping (Bool) -> Void) {
    if let template = customTemplate(for: id) {
      openCustom(url: url, template: template, completion: completion)
      return
    }
    guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else {
      completion(false)
      return
    }
    let config = NSWorkspace.OpenConfiguration()
    config.activates = true
    NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config) { app, err in
      DispatchQueue.main.async {
        completion(app != nil && err == nil)
      }
    }
  }

  private func customTemplate(for id: String) -> String? {
    RuleStore.shared.customBrowsers()
      .first { ($0["id"] as? String) == id }?["template"] as? String
  }

  private func openCustom(url: URL, template raw: String, completion: @escaping (Bool) -> Void) {
    let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)

    // Case A: Direct .app bundle path (e.g. /Applications/AdsPower Global.app)
    if trimmed.hasPrefix("/"), trimmed.hasSuffix(".app"), !trimmed.contains("{url") {
      let appURL = URL(fileURLWithPath: trimmed)
      let config = NSWorkspace.OpenConfiguration()
      config.activates = true
      NSWorkspace.shared.open([url], withApplicationAt: appURL, configuration: config) { app, err in
        DispatchQueue.main.async { completion(app != nil && err == nil) }
      }
      return
    }

    // Case B: URL scheme template (e.g. adspower://... or googlechrome://{url_noscheme})
    if let schemeRange = trimmed.range(of: "://"),
       !trimmed[..<schemeRange.lowerBound].contains(" ") {
      guard let expanded = expandURLTemplate(trimmed, url: url) else {
        completion(false)
        return
      }
      let ok = NSWorkspace.shared.open(expanded)
      completion(ok)
      return
    }

    // Case C: CLI command / shell script template (supports fingerprint browser profiles,
    // Chrome --profile-directory, local API curl scripts, etc.)
    let command = expandShellTemplate(trimmed, url: url)
    DispatchQueue.global(qos: .userInitiated).async {
      let proc = Process()
      proc.executableURL = URL(fileURLWithPath: "/bin/zsh")
      proc.arguments = ["-lc", command]
      do {
        try proc.run()
        DispatchQueue.main.async { completion(true) }
      } catch {
        DispatchQueue.main.async { completion(false) }
      }
    }
  }

  private func expandURLTemplate(_ template: String, url: URL) -> URL? {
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

  private func expandShellTemplate(_ template: String, url: URL) -> String {
    let full = url.absoluteString
    var noScheme = full
    if let range = full.range(of: "://") { noScheme = String(full[range.upperBound...]) }
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "-._~")
    let encoded = full.addingPercentEncoding(withAllowedCharacters: allowed) ?? full
    return template
      .replacingOccurrences(of: "{url_encoded}", with: shellQuote(encoded))
      .replacingOccurrences(of: "{url_noscheme}", with: shellQuote(noScheme))
      .replacingOccurrences(of: "{url}", with: shellQuote(full))
  }

  private func shellQuote(_ s: String) -> String {
    "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }

  private func scanFingerprintApps() -> [URL] {
    let fm = FileManager.default
    let dirs = [
      URL(fileURLWithPath: "/Applications"),
      fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
    ]
    var found: [URL] = []
    for dir in dirs {
      guard let entries = try? fm.contentsOfDirectory(
        at: dir, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles]
      ) else { continue }
      for entry in entries where entry.pathExtension.lowercased() == "app" {
        let lower = entry.deletingPathExtension().lastPathComponent.lowercased()
        if Self.fingerprintKeywords.contains(where: { lower.contains($0) }) {
          found.append(entry)
        }
      }
    }
    return found
  }

  private func displayName(for appURL: URL, bundle: Bundle) -> String {
    if let name = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String, !name.isEmpty {
      return name
    }
    if let name = bundle.object(forInfoDictionaryKey: "CFBundleName") as? String, !name.isEmpty {
      return name
    }
    return appURL.deletingPathExtension().lastPathComponent
  }

  private func iconData(for appURL: URL, key: String) -> FlutterStandardTypedData? {
    if let cached = iconCache[key] { return cached }
    let img = NSWorkspace.shared.icon(forFile: appURL.path)
    let size = NSSize(width: 96, height: 96)
    let rep = NSBitmapImageRep(
      bitmapDataPlanes: nil,
      pixelsWide: Int(size.width),
      pixelsHigh: Int(size.height),
      bitsPerSample: 8,
      samplesPerPixel: 4,
      hasAlpha: true,
      isPlanar: false,
      colorSpaceName: .deviceRGB,
      bytesPerRow: 0,
      bitsPerPixel: 0
    )
    guard let bitmap = rep else { return nil }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    img.draw(in: NSRect(origin: .zero, size: size), from: .zero, operation: .sourceOver, fraction: 1.0)
    NSGraphicsContext.restoreGraphicsState()
    guard let png = bitmap.representation(using: .png, properties: [:]) else { return nil }
    let typed = FlutterStandardTypedData(bytes: png)
    iconCache[key] = typed
    return typed
  }
}
