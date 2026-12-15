// automatisch kopiert aus Shared/ExternalScreen.swift – dort ändern, dann tools/playgrounds.sh
import UIKit
import WebKit

/// Zweiter Bildschirm (AirPlay oder Kabel): statt das iPad zu spiegeln, zeigt die App hier eigenen Inhalt –
/// z. B. die Präsentation in 16:9, während das iPad die Steuerung zeigt. Die Seite im Hauptfenster steuert das über
/// pfNative.call('screen.show' | 'screen.send'). Ohne Auftrag zeigt der Bildschirm ein ruhiges Standbild.
final class ExternalSceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        let vc = ExternalScreenController()
        w.rootViewController = vc
        w.isHidden = false
        window = w
        Bridge.shared.external = vc
        Bridge.shared.emit(["type": "screen", "connected": true,
                            "width": Double(ws.screen.bounds.width), "height": Double(ws.screen.bounds.height)])
    }

    func sceneDidDisconnect(_ scene: UIScene) {
        Bridge.shared.external = nil
        window = nil
        Bridge.shared.emit(["type": "screen", "connected": false])
    }
}

final class ExternalScreenController: UIViewController {
    private var webView: WKWebView!

    override func loadView() {
        let cfg = WKWebViewConfiguration()
        cfg.websiteDataStore = .default()
        cfg.allowsInlineMediaPlayback = true
        cfg.mediaTypesRequiringUserActionForPlayback = []
        webView = WKWebView(frame: .zero, configuration: cfg)
        webView.isOpaque = false
        webView.backgroundColor = .black
        webView.scrollView.isScrollEnabled = false
        webView.scrollView.contentInsetAdjustmentBehavior = .never
        if #available(iOS 16.4, *) { webView.isInspectable = true }
        view = webView
    }

    override func viewDidLoad() { super.viewDidLoad(); showIdle() }

    func show(url: URL) { webView.load(URLRequest(url: url)) }
    func show(html: String) { webView.loadHTMLString(html, baseURL: AppConfig.startURL) }

    func showIdle() {
        show(html: """
        <meta name=viewport content="width=device-width,initial-scale=1"><body style="margin:0;height:100vh;display:grid;place-items:center;background:#1b1733;color:#d8d0fb;font:600 3vw -apple-system">\(AppConfig.appName)</body>
        """)
    }

    /// Nachricht an die Seite auf dem zweiten Bildschirm: Ereignis „pfscreen“ mit detail = args
    func send(_ args: [String: Any]) {
        guard let d = try? JSONSerialization.data(withJSONObject: args), let json = String(data: d, encoding: .utf8) else { return }
        webView.evaluateJavaScript("window.dispatchEvent(new CustomEvent('pfscreen',{detail:\(json)}))")
    }
}
