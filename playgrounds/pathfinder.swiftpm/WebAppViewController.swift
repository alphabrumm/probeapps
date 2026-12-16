// automatisch kopiert aus Shared/WebAppViewController.swift – dort ändern, dann tools/playgrounds.sh
import UIKit
import WebKit

/// Vollbild-WebView für probe bzw. pathfinder mit Brücke `window.pfNative` (siehe Bridge.swift und README).
final class WebAppViewController: UIViewController, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
    private(set) var webView: WKWebView!
    private var startURL: URL
    private var downloadURL: URL?
    private(set) var panel: WebPanel?
    private var panelStore: (group: String, store: WKWebsiteDataStore)?
    private var displayRegistration: AnyObject?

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
        view = UIView()
        view.backgroundColor = .systemBackground
        view.addSubview(webView)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        registerExternalScreen()
        webView.load(URLRequest(url: startURL))
    }

    override var prefersHomeIndicatorAutoHidden: Bool { true }

    /// Ab iPadOS 27 (mit Xcode 27 gebaut) gibt es den zweiten Bildschirm nur noch nach Anmeldung; davor verbindet ihn
    /// das System von selbst (AppDelegate, configurationForConnecting)
    private func registerExternalScreen() {
        #if compiler(>=6.4)
        if #available(iOS 27.0, *) {
            let c = UISceneConfiguration()
            c.delegateClass = ExternalSceneDelegate.self
            displayRegistration = registerSceneAccessory(UISceneAccessory.externalNonInteractive(sceneConfiguration: c))
        }
        #endif
    }

    // MARK: Website neben dem Lernpfad (siehe WebPanel.swift)

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutPanel()
    }

    /// Quer: nebeneinander; hochkant oder schmales Fenster: Website oben, Lernpfad unten
    private func layoutPanel() {
        let b = view.bounds
        guard let p = panel else { webView.frame = b; return }
        var page = b, site = b
        if b.width >= 900 && b.width > b.height {
            let half = (b.width / 2).rounded()
            site = CGRect(x: p.left ? 0 : half, y: 0, width: p.left ? half : b.width - half, height: b.height)
            page = CGRect(x: p.left ? half : 0, y: 0, width: p.left ? b.width - half : half, height: b.height)
        } else {
            let half = (b.height / 2).rounded()
            site = CGRect(x: 0, y: 0, width: b.width, height: half)
            page = CGRect(x: 0, y: half, width: b.width, height: b.height - half)
        }
        webView.frame = page
        p.view.frame = p.isFull ? b : site
    }

    /// group: Kennung des Lernpfads – Cookies bleiben nur innerhalb derselben Gruppe und nur im Arbeitsspeicher
    func openPanel(grant: WebGrant, title: String, left: Bool, group: String) {
        closePanel(clear: false, notify: false)
        if panelStore?.group != group { panelStore = (group, .nonPersistent()) }
        let p = WebPanel(grant: grant, title: title, left: left, store: panelStore!.store)
        p.onClose = { [weak self] in self?.closePanel(clear: false) }
        p.onLayout = { [weak self] in UIView.animate(withDuration: 0.25) { self?.layoutPanel() } }
        panel = p
        addChild(p); view.addSubview(p.view); p.didMove(toParent: self)
        layoutPanel()
    }

    func closePanel(clear: Bool, notify: Bool = true) {
        if clear { panelStore = nil }
        guard let p = panel else { return }
        panel = nil
        p.shutDown()
        p.willMove(toParent: nil); p.view.removeFromSuperview(); p.removeFromParent()
        layoutPanel()
        if notify { Bridge.shared.emit(["type": "web", "open": false]) }
    }

    // Die Seite wechselt (Übersicht, andere Einheit, Neuladen): Website zu, Fokus-Meldung aus – die neue Seite meldet sich selbst
    func webView(_ webView: WKWebView, didCommit navigation: WKNavigation!) {
        closePanel(clear: false, notify: false)
        FocusWatch.shared.clear()
    }

    /// Link von außen (QR-Code, anderes Programm): nur eigene Seiten öffnen
    func open(deepLink url: URL) {
        if AppConfig.switchInstance(url) { startURL = AppConfig.startURL; webView.load(URLRequest(url: startURL)); return }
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
            if !Exam.shared.active { UIApplication.shared.open(url) }
            return decisionHandler(.cancel)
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
        <meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="color-scheme" content="light dark">
        <style>body{font:20px -apple-system;display:grid;place-items:center;min-height:90vh;margin:0;text-align:center;color:#241f3d;background:#faf8ff}
        p{margin:14px 24px}a{display:inline-block;padding:12px 22px;border-radius:12px;background:#6a3fd1;color:#fff;text-decoration:none}
        @media(prefers-color-scheme:dark){body{color:#ece8ff;background:#1b1733}a{background:#cdbdff;color:#1b1733}}</style>
        <div><svg viewBox="0 0 24 24" width="64" height="64" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">
        <path d="M3 3l18 18M8.5 16.4a5 5 0 0 1 7 0M5 12.9a10 10 0 0 1 5.2-2.7M19 12.9a10 10 0 0 0-2-1.5M2 8.8a15 15 0 0 1 4.2-2.6M22 8.8a15 15 0 0 0-11.3-3.7M12 20h.01"/></svg>
        <p><b>Keine Verbindung</b></p><p>\(e.localizedDescription)</p><p><a href="\(startURL.absoluteString)">Nochmal versuchen</a></p></div>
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
