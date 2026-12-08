import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var queuedURLs: [URL] = []

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    // Keep running in the background so incoming links route instantly.
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    if !flag {
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    guard let plugin = RouterPlugin.shared else {
      queuedURLs.append(contentsOf: urls)
      return
    }
    for url in urls {
      plugin.handleIncomingURL(url)
    }
  }

  func drainQueuedURLs() {
    guard let plugin = RouterPlugin.shared, !queuedURLs.isEmpty else { return }
    let urls = queuedURLs
    queuedURLs.removeAll()
    for url in urls {
      plugin.handleIncomingURL(url)
    }
  }
}
