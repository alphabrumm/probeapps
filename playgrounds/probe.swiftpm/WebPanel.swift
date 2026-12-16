// automatisch kopiert aus Shared/WebPanel.swift – dort ändern, dann tools/playgrounds.sh
import UIKit
import WebKit

/// Browserfenster für Websites, die ein Lernpfad freigibt (Baustein „Website“).
/// Es liegt neben dem Lernpfad und lässt nur zu, was freigegeben ist – ohne Adresszeile.
///  - fremde Seiten bekommen keine Brücke (pfNative), keine Kamera und kein Mikrofon
///  - Cookies und Verlauf liegen nur im Arbeitsspeicher (je Lernpfad) und sind danach weg
struct WebGrant {
    enum Scope { case page, site }
    let home: URL
    let scope: Scope
    private(set) var extra: [URL] = []   // wohin die Startadresse beim ersten Laden weiterleitet

    /// Nur https; http wird angehoben, alles andere abgelehnt
    static func clean(_ s: String) -> URL? {
        guard var c = URLComponents(string: s.trimmingCharacters(in: .whitespacesAndNewlines)), let h = c.host, h.contains("."),
              c.user == nil, c.password == nil, ["http", "https"].contains(c.scheme?.lowercased() ?? "") else { return nil }
        c.scheme = "https"
        if c.port == 80 { c.port = nil }
        return c.url
    }

    init(home: URL, scope: Scope) { self.home = home; self.scope = scope }

    mutating func settle(_ url: URL) { if !allows(url) { extra.append(url) } }

    func allows(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let h = url.host?.lowercased() else { return false }
        return ([home] + extra).contains { base in
            let b = Self.bare(base.host ?? "")
            switch scope {
            case .site: return !b.isEmpty && (h == b || h.hasSuffix("." + b))
            case .page: return Self.bare(h) == b && Self.path(url) == Self.path(base) && (url.query ?? "") == (base.query ?? "")
            }
        }
    }

    private static func bare(_ h: String) -> String { let l = h.lowercased(); return l.hasPrefix("www.") ? String(l.dropFirst(4)) : l }
    private static func path(_ u: URL) -> String { var p = u.path; while p.count > 1, p.hasSuffix("/") { p.removeLast() }; return p.isEmpty ? "/" : p }
}

final class WebPanel: UIViewController, WKNavigationDelegate, WKUIDelegate {
    private(set) var isFull = false
    let left: Bool
    var onClose: (() -> Void)?
    var onLayout: (() -> Void)?

    private var grant: WebGrant
    private let name: String
    private let web: WKWebView
    private var settled = false
    private var urlObs: NSKeyValueObservation?
    private var loadObs: NSKeyValueObservation?
    private let titleLabel = UILabel(), hostLabel = UILabel(), notice = UILabel(), spinner = UIActivityIndicatorView(style: .medium)
    private var backButton = UIButton(type: .system), fullButton = UIButton(type: .system)
    private var noticeTimer: Timer?

    init(grant: WebGrant, title: String, left: Bool, store: WKWebsiteDataStore) {
        self.grant = grant; self.name = title; self.left = left
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = store
        cfg.allowsInlineMediaPlayback = true
        cfg.preferences.javaScriptCanOpenWindowsAutomatically = false
        web = WKWebView(frame: .zero, configuration: cfg)
        super.init(nibName: nil, bundle: nil)
    }
    required init?(coder: NSCoder) { fatalError("nicht verwendet") }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsLinkPreview = false
        web.allowsBackForwardNavigationGestures = true

        backButton = button("chevron.left", "Zurück") { [weak self] in self?.web.goBack() }
        let reload = button("arrow.clockwise", "Neu laden") { [weak self] in self?.reload() }
        fullButton = button("arrow.up.left.and.arrow.down.right", "Groß anzeigen") { [weak self] in self?.toggleFull() }
        let close = button("xmark", "Website schließen") { [weak self] in self?.onClose?() }

        titleLabel.font = .preferredFont(forTextStyle: .headline); titleLabel.text = name.isEmpty ? (grant.home.host ?? "Website") : name
        hostLabel.font = .preferredFont(forTextStyle: .caption1); hostLabel.textColor = .secondaryLabel; hostLabel.text = grant.home.host
        for l in [titleLabel, hostLabel] { l.lineBreakMode = .byTruncatingTail; l.setContentCompressionResistancePriority(.defaultLow, for: .horizontal) }
        let labels = UIStackView(arrangedSubviews: [titleLabel, hostLabel]); labels.axis = .vertical
        let bar = UIStackView(arrangedSubviews: [backButton, reload, labels, spinner, fullButton, close])
        bar.spacing = 4; bar.alignment = .center
        spinner.hidesWhenStopped = true
        let line = UIView(); line.backgroundColor = .separator

        notice.font = .preferredFont(forTextStyle: .subheadline); notice.textColor = .systemBackground; notice.backgroundColor = .label
        notice.textAlignment = .center; notice.numberOfLines = 0; notice.layer.cornerRadius = 12; notice.clipsToBounds = true; notice.alpha = 0

        for v in [bar, line, web, notice] { v.translatesAutoresizingMaskIntoConstraints = false; view.addSubview(v) }
        let g = view.safeAreaLayoutGuide
        NSLayoutConstraint.activate([
            bar.topAnchor.constraint(equalTo: g.topAnchor), bar.heightAnchor.constraint(equalToConstant: 50),
            bar.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 6), bar.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -6),
            line.topAnchor.constraint(equalTo: bar.bottomAnchor), line.heightAnchor.constraint(equalToConstant: 0.5),
            line.leadingAnchor.constraint(equalTo: view.leadingAnchor), line.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            web.topAnchor.constraint(equalTo: line.bottomAnchor), web.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            web.leadingAnchor.constraint(equalTo: view.leadingAnchor), web.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            notice.bottomAnchor.constraint(equalTo: g.bottomAnchor, constant: -20), notice.heightAnchor.constraint(greaterThanOrEqualToConstant: 44),
            notice.leadingAnchor.constraint(equalTo: g.leadingAnchor, constant: 24), notice.trailingAnchor.constraint(equalTo: g.trailingAnchor, constant: -24),
        ])
        // Seiten, die ihren Inhalt ohne Neuladen wechseln (z. B. Videoportale), melden sich nur über die Adresse
        urlObs = web.observe(\.url, options: [.new]) { [weak self] _, _ in self?.urlChanged() }
        loadObs = web.observe(\.isLoading, options: [.new]) { [weak self] w, _ in w.isLoading ? self?.spinner.startAnimating() : self?.spinner.stopAnimating() }
        backButton.isEnabled = false
        web.load(URLRequest(url: grant.home))
    }

    private func button(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> UIButton {
        let b = UIButton(type: .system, primaryAction: UIAction { _ in action() })
        b.setImage(UIImage(systemName: symbol), for: .normal)
        b.accessibilityLabel = label
        b.widthAnchor.constraint(equalToConstant: 44).isActive = true
        b.heightAnchor.constraint(equalToConstant: 44).isActive = true
        return b
    }

    private func toggleFull() {
        isFull.toggle()
        fullButton.setImage(UIImage(systemName: isFull ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right"), for: .normal)
        fullButton.accessibilityLabel = isFull ? "Neben dem Lernpfad anzeigen" : "Groß anzeigen"
        onLayout?()
    }

    private func reload() { if let u = web.url, grant.allows(u) { web.reload() } else { web.load(URLRequest(url: grant.home)) } }

    func shutDown() {
        urlObs = nil; loadObs = nil; noticeTimer?.invalidate()
        web.stopLoading(); web.navigationDelegate = nil; web.uiDelegate = nil
        web.loadHTMLString("", baseURL: nil) // Ton und Video sofort aus
    }

    private func show(_ text: String) {
        notice.text = text
        UIAccessibility.post(notification: .announcement, argument: text)
        UIView.animate(withDuration: 0.2) { self.notice.alpha = 1 }
        noticeTimer?.invalidate()
        noticeTimer = Timer.scheduledTimer(withTimeInterval: 3.5, repeats: false) { [weak self] _ in
            UIView.animate(withDuration: 0.3) { self?.notice.alpha = 0 }
        }
    }
    private func blocked() { show("Diese Seite ist nicht freigegeben.") }

    private func urlChanged() {
        backButton.isEnabled = web.canGoBack
        hostLabel.text = web.url?.host ?? grant.home.host
        guard settled, let u = web.url, u.scheme != "about", !grant.allows(u) else { return }
        blocked()
        web.stopLoading()
        web.load(URLRequest(url: grant.home))
    }

    // MARK: Navigation – nur Freigegebenes

    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        guard let url = action.request.url else { return decisionHandler(.cancel) }
        let scheme = url.scheme?.lowercased() ?? ""
        if action.targetFrame?.isMainFrame == false { // eingebettete Teile der Seite (z. B. Videos, Karten)
            return decisionHandler(["http", "https", "about", "blob", "data"].contains(scheme) ? .allow : .cancel)
        }
        if scheme == "about" { return decisionHandler(.allow) }
        if action.shouldPerformDownload { show("Herunterladen ist hier nicht möglich."); return decisionHandler(.cancel) }
        if grant.allows(url) { return decisionHandler(.allow) }
        // Weiterleitung der Startadresse beim ersten Laden (z. B. auf www. oder eine neue Adresse), nie ein Tipp des Kindes
        if !settled, scheme == "https", action.navigationType == .other { return decisionHandler(.allow) }
        blocked()
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, decidePolicyFor response: WKNavigationResponse, decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
        if response.canShowMIMEType { return decisionHandler(.allow) }
        if response.isForMainFrame { show("Diese Datei lässt sich hier nicht anzeigen.") }
        decisionHandler(.cancel)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if !settled, let u = webView.url, u.scheme == "https" { grant.settle(u); settled = true }
        backButton.isEnabled = webView.canGoBack
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        let e = error as NSError
        if e.code == NSURLErrorCancelled || e.domain == "WebKitErrorDomain" { return }
        show("Die Seite lässt sich nicht laden. \(e.localizedDescription)")
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { reload() }

    // Links in neue Fenster: im selben Fenster öffnen, wenn freigegeben
    func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration, for action: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
        if let url = action.request.url, grant.allows(url) { webView.load(URLRequest(url: url)) } else { blocked() }
        return nil
    }

    func webView(_ webView: WKWebView, requestMediaCapturePermissionFor origin: WKSecurityOrigin, initiatedByFrame frame: WKFrameInfo,
                 type: WKMediaCaptureType, decisionHandler: @escaping (WKPermissionDecision) -> Void) { decisionHandler(.deny) }
}
