import UIKit
import WebKit

/// Built-in WKWebView browser that also resolves redirects / short links:
/// whenever navigation lands on a URL matching a rule for another browser,
/// it stops loading, launches that browser, and dismisses itself.
final class InAppBrowserViewController: UIViewController, WKNavigationDelegate, UITextFieldDelegate {
  private let webView = WKWebView(frame: .zero, configuration: WKWebViewConfiguration())
  private let addressField = UITextField()
  private let progress = UIProgressView(progressViewStyle: .bar)
  private var observations: [NSKeyValueObservation] = []
  private let initialURL: URL?
  private var initialHost: String?
  private var hasRouted = false
  private var hasPrompted = false
  private var activeResolver: RedirectResolver?
  private let onRequestChooser: ((URL) -> Void)?

  init(url: URL?, onRequestChooser: ((URL) -> Void)? = nil) {
    initialURL = url
    initialHost = InAppBrowserViewController.normalizeHost(url?.host)
    self.onRequestChooser = onRequestChooser
    super.init(nibName: nil, bundle: nil)
    modalPresentationStyle = .fullScreen
  }

  required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

  override func viewDidLoad() {
    super.viewDidLoad()
    view.backgroundColor = .systemBackground

    addressField.borderStyle = .roundedRect
    addressField.placeholder = "输入网址或搜索"
    addressField.keyboardType = .webSearch
    addressField.autocapitalizationType = .none
    addressField.autocorrectionType = .no
    addressField.clearButtonMode = .whileEditing
    addressField.returnKeyType = .go
    addressField.delegate = self

    let close = UIButton(type: .system)
    close.setTitle("完成", for: .normal)
    close.addTarget(self, action: #selector(closeTapped), for: .touchUpInside)

    let top = UIStackView(arrangedSubviews: [addressField, close])
    top.spacing = 8
    top.translatesAutoresizingMaskIntoConstraints = false

    webView.navigationDelegate = self
    webView.allowsBackForwardNavigationGestures = true
    webView.translatesAutoresizingMaskIntoConstraints = false
    progress.translatesAutoresizingMaskIntoConstraints = false

    let toolbar = UIToolbar()
    toolbar.translatesAutoresizingMaskIntoConstraints = false
    toolbar.items = [
      UIBarButtonItem(image: UIImage(systemName: "chevron.backward"), style: .plain, target: self, action: #selector(goBack)),
      .flexibleSpace(),
      UIBarButtonItem(image: UIImage(systemName: "chevron.forward"), style: .plain, target: self, action: #selector(goForward)),
      .flexibleSpace(),
      UIBarButtonItem(image: UIImage(systemName: "arrow.clockwise"), style: .plain, target: self, action: #selector(reload)),
      .flexibleSpace(),
      UIBarButtonItem(image: UIImage(systemName: "safari"), style: .plain, target: self, action: #selector(chooseBrowser)),
      .flexibleSpace(),
      UIBarButtonItem(image: UIImage(systemName: "square.and.arrow.up"), style: .plain, target: self, action: #selector(share)),
    ]

    view.addSubview(top)
    view.addSubview(progress)
    view.addSubview(webView)
    view.addSubview(toolbar)
    let g = view.safeAreaLayoutGuide
    NSLayoutConstraint.activate([
      top.topAnchor.constraint(equalTo: g.topAnchor, constant: 8),
      top.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 12),
      top.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -12),
      progress.topAnchor.constraint(equalTo: top.bottomAnchor, constant: 8),
      progress.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      progress.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      webView.topAnchor.constraint(equalTo: progress.bottomAnchor),
      webView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      webView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      webView.bottomAnchor.constraint(equalTo: toolbar.topAnchor),
      toolbar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
      toolbar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
      toolbar.bottomAnchor.constraint(equalTo: g.bottomAnchor),
    ])

    observations = [
      webView.observe(\.estimatedProgress) { [weak self] wv, _ in
        self?.progress.setProgress(Float(wv.estimatedProgress), animated: true)
        self?.progress.isHidden = wv.estimatedProgress >= 1
      },
      webView.observe(\.url) { [weak self] wv, _ in
        guard let self = self, let url = wv.url else { return }
        if !self.addressField.isFirstResponder {
          self.addressField.text = url.absoluteString
        }
        _ = self.tryRoute(url)
      },
    ]

    if let url = initialURL {
      load(url)
    } else {
      addressField.becomeFirstResponder()
    }
  }

  func load(_ url: URL) {
    hasRouted = false
    hasPrompted = false
    initialHost = InAppBrowserViewController.normalizeHost(url.host)
    addressField.text = "正在解析 \(initialHost ?? url.absoluteString)…"
    progress.isHidden = false
    progress.setProgress(0.25, animated: true)

    let resolver = RedirectResolver()
    activeResolver = resolver
    resolver.resolve(
      initialURL: url,
      onHop: { [weak self] hopURL in
        guard let self = self else { return .stop }
        self.addressField.text = hopURL.absoluteString
        if self.tryRoute(hopURL) { return .routed }
        let hopHost = InAppBrowserViewController.normalizeHost(hopURL.host)
        let stay = hopHost == self.initialHost || LinkRouter.matchesSelfRule(for: hopURL)
        return stay ? .continue : .stop
      },
      completion: { [weak self] result in
        guard let self = self, !self.hasRouted else { return }
        self.activeResolver = nil
        let finalURL = result.finalURL
        self.addressField.text = finalURL.absoluteString
        if self.tryRoute(finalURL) { return }

        let finalHost = InAppBrowserViewController.normalizeHost(finalURL.host)
        if result.hopCount > 0,
           let finalHost = finalHost,
           let initialHost = self.initialHost,
           finalHost != initialHost {
          if self.tryRouteFallback(finalURL) { return }
          if RuleStore.shared.autoPromptAfterResolve, !self.hasPrompted {
            self.hasPrompted = true
            self.dismiss(animated: true) { [onRequestChooser = self.onRequestChooser] in
              onRequestChooser?(finalURL)
            }
            return
          }
        }
        self.webView.load(URLRequest(url: finalURL))
      }
    )
  }

  // MARK: - Redirect resolution & routing

  func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
               decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
    if let url = navigationAction.request.url,
       navigationAction.targetFrame?.isMainFrame != false {
      let scheme = url.scheme?.lowercased()
      if scheme == "http" || scheme == "https" {
        if tryRoute(url) {
          decisionHandler(.cancel)
          return
        }
      }
    }
    decisionHandler(.allow)
  }

  func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
    guard let url = webView.url else { return }
    if tryRoute(url) { return }
    maybeAutoPrompt(url)
  }

  private func tryRoute(_ url: URL) -> Bool {
    if hasRouted { return true }
    guard case .openExternal(let target) = LinkRouter.decide(for: url, allowSelf: false) else {
      return false
    }
    hasRouted = true
    webView.stopLoading()
    webView.loadHTMLString("", baseURL: nil)
    UIApplication.shared.open(target, options: [:]) { [weak self] ok in
      if ok {
        self?.dismiss(animated: false)
      } else {
        self?.hasRouted = false
      }
    }
    return true
  }

  private func tryRouteFallback(_ url: URL) -> Bool {
    if hasRouted { return true }
    guard case .openExternal(let target) = LinkRouter.decideFallback(for: url) else {
      return false
    }
    hasRouted = true
    webView.stopLoading()
    webView.loadHTMLString("", baseURL: nil)
    UIApplication.shared.open(target, options: [:]) { [weak self] ok in
      if ok {
        self?.dismiss(animated: false)
      } else {
        self?.hasRouted = false
      }
    }
    return true
  }

  private func maybeAutoPrompt(_ url: URL) {
    guard !hasRouted, !hasPrompted else { return }
    guard let currentHost = InAppBrowserViewController.normalizeHost(url.host),
          let initialHost = initialHost,
          currentHost != initialHost else { return }
    if tryRouteFallback(url) { return }
    guard RuleStore.shared.autoPromptAfterResolve else { return }
    hasPrompted = true
    dismiss(animated: true) { [onRequestChooser] in
      onRequestChooser?(url)
    }
  }

  private static func normalizeHost(_ host: String?) -> String? {
    guard var h = host?.lowercased(), !h.isEmpty else { return nil }
    if h.hasPrefix("www.") { h.removeFirst(4) }
    return h
  }

  // MARK: - Actions

  func textFieldShouldReturn(_ textField: UITextField) -> Bool {
    textField.resignFirstResponder()
    let text = (textField.text ?? "").trimmingCharacters(in: .whitespaces)
    guard !text.isEmpty else { return true }
    if let url = URL(string: text), url.scheme == "http" || url.scheme == "https" {
      load(url)
    } else if text.contains("."), !text.contains(" "), let url = URL(string: "https://" + text) {
      load(url)
    } else {
      let q = text.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? text
      if let url = URL(string: "https://www.bing.com/search?q=\(q)") { load(url) }
    }
    return true
  }

  @objc private func closeTapped() { dismiss(animated: true) }
  @objc private func goBack() { webView.goBack() }
  @objc private func goForward() { webView.goForward() }
  @objc private func reload() { webView.reload() }
  @objc private func chooseBrowser() {
    guard let url = webView.url ?? initialURL else { return }
    dismiss(animated: true) { [onRequestChooser] in
      onRequestChooser?(url)
    }
  }
  @objc private func share() {
    guard let url = webView.url else { return }
    let vc = UIActivityViewController(activityItems: [url], applicationActivities: nil)
    vc.popoverPresentationController?.sourceView = view
    present(vc, animated: true)
  }
}
