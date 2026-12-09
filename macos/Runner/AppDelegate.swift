import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private var queuedURLs: [URL] = []
  var launchedByURL = false

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    // Keep running silently in the background so incoming links route with zero cold-start delay.
    return false
  }

  override func applicationDidFinishLaunching(_ notification: Notification) {
    super.applicationDidFinishLaunching(notification)
    // If launched solely by clicking an external link, hide the main window unless the chooser needs it.
    if launchedByURL {
      mainFlutterWindow?.orderOut(nil)
    }
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    launchedByURL = false
    if !flag {
      mainFlutterWindow?.makeKeyAndOrderFront(nil)
      NSApp.activate(ignoringOtherApps: true)
    }
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }

  override func application(_ application: NSApplication, open urls: [URL]) {
    launchedByURL = true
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
