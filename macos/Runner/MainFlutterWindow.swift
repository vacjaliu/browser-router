import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    self.contentViewController = flutterViewController
    self.setContentSize(NSSize(width: 520, height: 760))
    self.minSize = NSSize(width: 420, height: 560)
    self.center()

    RegisterGeneratedPlugins(registry: flutterViewController)
    RouterPlugin.register(with: flutterViewController.registrar(forPlugin: "RouterPlugin"))
    (NSApp.delegate as? AppDelegate)?.drainQueuedURLs()

    super.awakeFromNib()
  }
}
