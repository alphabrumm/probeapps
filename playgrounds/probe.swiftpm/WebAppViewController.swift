// automatisch kopiert aus Shared/WebAppViewController.swift – dort ändern, dann tools/playgrounds.sh
import UIKit
import WebKit

/// Vollbild-WebView für probe bzw. pathfinder mit Brücke `window.pfNative` (siehe Bridge.swift und README).
final class WebAppViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private(set) var webView: WKWebView!
    private let startURL: URL
    private var downloadURL: URL?

    init(startURL: URL) { self.startURL = startURL; super.init(nibName: nil, bundle: nil) }
    required init?(coder: NSCoder) { fatalError("nicht verwendet") }

    override func loadView() {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()                      // dauerhaft (nicht „privat“)
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        cfg.applicationNameForUserAgent = "pfApp/\(AppConfig.version) (\(AppConfig.appName); iPadOS)"
        if #available(iOS 14.0, *) { cfg.defaultWebpagePreferences.allowsContentJavaScript = true }
        Bridge.shared.install(into: cfg.userContentController)
        webView = WKWebView(frame: .zero, configuration: cfg)
        webView.navigationDelegate = self
        webView.uiDelegate = self
        webView.allowsBackForwardNavigationGestures = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { webView.isInspectable = true } // Safari › Entwickler am Mac
        view = webView
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        webView.load(URLRequest(url: startURL))
    }

    override var prefersHomeIndicatorAutoHidden: Bool { true }

    /// Link von außen (QR-Code, anderes Programm): nur eigene Seiten öffnen
    func open(deepLink url: URL) {
        var target = url
        if url.scheme == AppConfig.appName, var c = URLComponents(url: startURL, resolvingAgainstBaseURL: false) {
            // probe://c.html?c=…#p=…  →  https://probe.pandapy.de/c.html?c=…#p=…
            c.path = "/" + (url.host ?? "") + url.path
            c.query = url.query; c.fragment = url.fragment
            target = c.url ?? startURL
        }
        if AppConfig.isAllowed(target) { webView.load(URLRequest(url: target)) }
    }

    // MARK: Navigation

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let scheme = url.scheme?.lowercased() ?? ""
        if ["about", "blob", "data"].contains(scheme) { return decisionHandler(.allow) }
        if scheme != "http" && scheme != "https" { // mailto:, tel:, …
            UIApplication.shared.open(url); return decisionHandler(.cancel)
        }
        if action.shouldPerformDownload { return decisionHandler(.download) }
        // Unterrahmen (Apps, Präsentationen) dürfen laden; Hauptfenster nur eigene Seiten und die ByCS-Anmeldung
        if action.targetFrame?.isMainFrame == false || AppConfig.isAllowed(url) { return decisionHandler(.allow) }
        if Exam.shared.active { return decisionHandler(.cancel) } // in der Prüfung nichts nach draußen
        UIApplication.shared.open(url)
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse,
                 decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if let r = response.response as? HTTPURLResponse,
           (r.value(forHTTPHeaderField: "Content-Disposition") ?? "").lowercased().hasPrefix("attachment") || !response.canShowMIMEType {
            return decisionHandler(.download)
        }
        decisionHandler(.allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) { download.delegate = self }
    func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) { download.delegate = self }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled || e.domain == "WebKitErrorDomain" { return }
        let html = """
        <meta name=viewport content="width=device-width,initial-scale=1"><body style="font:20px -apple-system;display:grid;place-items:center;height:90vh;text-align:center;color:#241f3d;background:#faf8ff">
        <div><p style="font-size:48px;margin:0">📡</p><p><b>Keine Verbindung</b><br>\(e.localizedDescription)</p>
        <p><a href="\(startURL.absoluteString)" style="display:inline-block;padding:12px 22px;border-radius:12px;background:#6a3fd1;color:#fff;text-decoration:none">Nochmal versuchen</a></p></div>
        """
        webView.loadHTMLString(html, baseURL: startURL)
    }

    // Absturz des Web-Prozesses (z. B. Speicher): neu laden statt weißer Seite
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { webView.reload() }

    // MARK: Neue Fenster (target=_blank, window.open)

    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                 for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url {
            if AppConfig.isAllowed(url) { webView.load(action.request) }
            else if !Exam.shared.active { UIApplication.shared.open(url) }
        }
        return nil
    }

    // MARK: alert / confirm / prompt (ohne diese Methoden zeigt WKWebView nichts an)

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping () -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler() })
        present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (Bool) -> Void) {
        let a = UIAlertController(title: nil, message: message, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in completionHandler(false) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(true) })
        present(a, animated: true)
    }

    func webView(_ webView: WKWebView, runJavaScriptTextInputPanelWithPrompt prompt: String, defaultText: String?,
                 initiatedByFrame frame: WKFrameInfo, completionHandler: @escaping (String?) -> Void) {
        let a = UIAlertController(title: nil, message: prompt, preferredStyle: .alert)
        a.addTextField { $0.text = defaultText }
        a.addAction(UIAlertAction(title: "Abbrechen", style: .cancel) { _ in completionHandler(nil) })
        a.addAction(UIAlertAction(title: "OK", style: .default) { _ in completionHandler(a.textFields?.first?.text) })
        present(a, animated: true)
    }

    // Kamera (QR-Codes scannen) für eigene Seiten ohne erneute Nachfrage der Webseite
    @available(iOS 15.0, *)
    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin,
                 initiatedByFrame frame: WKFrameInfo, type: WKMediaCaptureType,
                 decisionHandler: @escaping (WKPermissionDecision) -> Void) {
        decisionHandler(AppConfig.isAllowed(URL(string: "https://\(origin.host)")) ? .grant : .prompt)
    }

    // MARK: Downloads → Teilen-Menü

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let url = dir.appendingPathComponent(suggestedFilename)
        downloadURL = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let url = downloadURL, !Exam.shared.active else { return }
        share(items: [url])
    }

    func share(items: [Any]) {
        let vc = UIActivityViewController(activityItems: items, applicationActivities: nil)
        vc.popoverPresentationController?.sourceView = view
        vc.popoverPresentationController?.sourceRect = CGRect(x: view.bounds.midX, y: 60, width: 1, height: 1)
        present(vc, animated: true)
    }

    // MARK: Drucken (window.print tut in WKWebView sonst nichts)

    func printPage() {
        let pc = UIPrintInteractionController.shared
        let info = UIPrintInfo(dictionary: nil)
        info.outputType = .general
        info.jobName = webView.title ?? AppConfig.appName
        pc.printInfo = info
        pc.printFormatter = webView.viewPrintFormatter()
        pc.present(from: CGRect(x: view.bounds.midX, y: 60, width: 1, height: 1), in: view, animated: true)
    }
}
