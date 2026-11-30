import Foundation

/// Resolves HTTP 301/302/303/307/308 redirects (plus HTML meta-refresh and simple
/// JS location redirects) over plain HTTP before falling back to WKWebView.
final class RedirectResolver: NSObject, URLSessionTaskDelegate {
  enum HopAction { case routed, `continue`, stop }

  struct Result {
    let finalURL: URL
    let hopCount: Int
  }

  private static let maxHops = 10
  private static let timeout: TimeInterval = 4
  private static let userAgent =
    "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1"

  private lazy var session: URLSession = {
    let config = URLSessionConfiguration.ephemeral
    config.timeoutIntervalForRequest = Self.timeout
    config.timeoutIntervalForResource = Self.timeout
    return URLSession(configuration: config, delegate: self, delegateQueue: nil)
  }()

  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    // Capture redirects manually hop-by-hop instead of auto-following.
    completionHandler(nil)
  }

  func resolve(
    initialURL: URL,
    onHop: @escaping (URL) -> HopAction,
    completion: @escaping (Result) -> Void
  ) {
    var visited: Set<String> = [initialURL.absoluteString]
    step(current: initialURL, hops: 0, visited: &visited, onHop: onHop, completion: completion)
  }

  private func step(
    current: URL,
    hops: Int,
    visited: inout Set<String>,
    onHop: @escaping (URL) -> HopAction,
    completion: @escaping (Result) -> Void
  ) {
    guard hops < Self.maxHops else {
      finish(Result(finalURL: current, hopCount: hops), completion: completion)
      return
    }

    var req = URLRequest(url: current)
    req.httpMethod = "GET"
    req.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
    req.setValue("text/html,application/xhtml+xml,*/*;q=0.8", forHTTPHeaderField: "Accept")

    var visitedCopy = visited
    let task = session.dataTask(with: req) { [weak self] data, response, _ in
      guard let self = self, let http = response as? HTTPURLResponse else {
        self?.finish(Result(finalURL: current, hopCount: hops), completion: completion)
        return
      }

      var nextURL: URL?
      if (300...399).contains(http.statusCode),
         let loc = http.value(forHTTPHeaderField: "Location")?.trimmingCharacters(in: .whitespacesAndNewlines),
         !loc.isEmpty {
        nextURL = URL(string: loc, relativeTo: current)?.absoluteURL
      } else if (200...299).contains(http.statusCode),
                let data = data,
                let html = String(data: data.prefix(32 * 1024), encoding: .utf8) {
        nextURL = Self.extractHtmlRedirect(base: current, html: html)
      }

      guard let next = nextURL,
            let scheme = next.scheme?.lowercased(),
            (scheme == "http" || scheme == "https"),
            !visitedCopy.contains(next.absoluteString) else {
        self.finish(Result(finalURL: current, hopCount: hops), completion: completion)
        return
      }
      visitedCopy.insert(next.absoluteString)

      DispatchQueue.main.async {
        switch onHop(next) {
        case .routed:
          self.session.invalidateAndCancel()
        case .stop:
          self.finish(Result(finalURL: next, hopCount: hops + 1), completion: completion)
        case .continue:
          var mutableVisited = visitedCopy
          self.step(
            current: next,
            hops: hops + 1,
            visited: &mutableVisited,
            onHop: onHop,
            completion: completion
          )
        }
      }
    }
    task.resume()
  }

  private func finish(_ result: Result, completion: @escaping (Result) -> Void) {
    session.invalidateAndCancel()
    DispatchQueue.main.async { completion(result) }
  }

  private static func extractHtmlRedirect(base: URL, html: String) -> URL? {
    let patterns = [
      #"<meta[^>]+http-equiv\s*=\s*["']?refresh["']?[^>]+content\s*=\s*["'][^"']*url\s*=\s*([^"'\s>]+)"#,
      #"<meta[^>]+content\s*=\s*["'][^"']*url\s*=\s*([^"'\s>]+)[^>]+http-equiv\s*=\s*["']?refresh["']?"#,
      #"(?:window\.)?location(?:\.href\s*=|\.replace\s*\()\s*["'](https?://[^"']+)["']"#,
    ]
    for pattern in patterns {
      guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
            let match = regex.firstMatch(in: html, range: NSRange(html.startIndex..., in: html)),
            match.numberOfRanges > 1,
            let range = Range(match.range(at: 1), in: html) else {
        continue
      }
      let raw = String(html[range])
        .replacingOccurrences(of: "&amp;", with: "&")
        .replacingOccurrences(of: "\\/", with: "/")
        .trimmingCharacters(in: .whitespacesAndNewlines)
      if let url = URL(string: raw, relativeTo: base)?.absoluteURL {
        return url
      }
    }
    return nil
  }
}
