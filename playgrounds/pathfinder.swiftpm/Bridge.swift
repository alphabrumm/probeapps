// automatisch kopiert aus Shared/Bridge.swift – dort ändern, dann tools/playgrounds.sh
import UIKit
import WebKit
import Security

/// Brücke zwischen der Webseite und der App.
/// In der Seite: `window.pfNative` (nur vorhanden, wenn die Seite in der App läuft)
///   await pfNative.call('exam.start')            → Prüfungssperre an (AAC)
///   await pfNative.call('exam.stop')
///   await pfNative.call('screen.state')          → { connected: true/false }
///   await pfNative.call('screen.show', { url })  → Seite auf dem zweiten Bildschirm (AirPlay/Kabel) zeigen
///   await pfNative.call('screen.send', { … })    → Nachricht an die Seite auf dem zweiten Bildschirm (Ereignis „pfscreen“)
///   await pfNative.call('store.set', { key, value }) / ('store.get', { key }) / ('store.remove', { key }) → Schlüsselbund
///   await pfNative.call('web.open', { url, title, scope: 'seite' | 'website', side: 'links' | 'rechts', group }) → freigegebene Website neben der Seite
///   await pfNative.call('web.close', { clear })  → schließen; clear: auch Cookies und Verlauf sofort vergessen
///   await pfNative.call('focus.watch', { url, body }) / ('focus.clear') → diesen Aufruf senden, sobald die App verlassen wird
///   await pfNative.call('print') · ('open', { url })
/// Ereignisse an die Seite: window 'pfnative' mit detail { type: 'exam' | 'screen' | 'web', … }
final class Bridge: NSObject, WKScriptMessageHandlerWithReply {
    static let shared = Bridge()
    weak var main: WebAppViewController?
    weak var external: ExternalScreenController?

    func install(into ucc: WKUserContentController) {
        let js = """
        (function(){
          if (window.pfNative) return;
          const call = (cmd, args) => window.webkit.messageHandlers.pfNative.postMessage({ cmd: cmd, args: args || {} });
          window.pfNative = { app: '\(AppConfig.appName)', version: '\(AppConfig.version)', platform: 'ipados', call: call };
          window.print = () => { call('print'); };
          window.dispatchEvent(new Event('pfnative-ready'));
        })();
        """
        // nur im Hauptrahmen: eingebettete Apps und Präsentationen bekommen keinen Zugriff auf die Brücke
        ucc.addUserScript(WKUserScript(source: js, injectionTime: .atDocumentStart, forMainFrameOnly: true))
        ucc.addScriptMessageHandler(self, contentWorld: .page, name: "pfNative")
    }

    func userContentController(_ ucc: WKUserContentController, didReceive message: WKScriptMessage,
                               replyHandler: @escaping (Any?, String?) -> Void) {
        // nur eigene Seiten im Hauptrahmen dürfen die Brücke benutzen
        guard message.frameInfo.isMainFrame, AppConfig.isAllowed(message.frameInfo.request.url),
              let body = message.body as? [String: Any], let cmd = body["cmd"] as? String else {
            return replyHandler(nil, "nicht erlaubt")
        }
        let args = body["args"] as? [String: Any] ?? [:]
        switch cmd {
        case "web.open":
            if Exam.shared.active { return replyHandler(nil, "in der Prüfung nicht möglich") }
            guard let m = main, let u = WebGrant.clean(args["url"] as? String ?? "") else { return replyHandler(nil, "Adresse nicht möglich") }
            m.openPanel(grant: WebGrant(home: u, scope: args["scope"] as? String == "website" ? .site : .page), title: args["title"] as? String ?? "",
                        left: args["side"] as? String == "links", group: args["group"] as? String ?? "")
            replyHandler(["open": true], nil)
        case "web.close": main?.closePanel(clear: args["clear"] as? Bool ?? false); replyHandler(["open": false], nil)
        case "focus.watch":
            let ok = FocusWatch.shared.watch(url: args["url"] as? String ?? "", body: args["body"] as? [String: Any] ?? [:], page: message.frameInfo.request.url)
            ok ? replyHandler(["watching": true], nil) : replyHandler(nil, "Adresse nicht möglich")
        case "focus.clear": FocusWatch.shared.clear(); replyHandler(["watching": false], nil)
        case "exam.start":
            main?.closePanel(clear: true)
            Exam.shared.start { ok, err in replyHandler(["active": ok], err) }
        case "exam.stop": Exam.shared.stop { replyHandler(["active": false], nil) }
        case "exam.state": replyHandler(["active": Exam.shared.active, "available": Exam.available], nil)
        case "screen.state": replyHandler(["connected": external != nil], nil)
        case "screen.show":
            guard let ext = external else { return replyHandler(nil, "kein zweiter Bildschirm") }
            if let s = args["url"] as? String, let u = URL(string: s), AppConfig.isAllowed(u) { ext.show(url: u) }
            else if let html = args["html"] as? String { ext.show(html: html) }
            else { ext.showIdle() }
            replyHandler(["ok": true], nil)
        case "screen.send":
            guard let ext = external else { return replyHandler(nil, "kein zweiter Bildschirm") }
            ext.send(args); replyHandler(["ok": true], nil)
        case "store.set":
            guard let k = args["key"] as? String, let v = args["value"] as? String else { return replyHandler(nil, "key/value fehlt") }
            replyHandler(["ok": Keychain.set(k, v)], nil)
        case "store.get":
            guard let k = args["key"] as? String else { return replyHandler(nil, "key fehlt") }
            replyHandler(Keychain.get(k), nil)
        case "store.remove":
            guard let k = args["key"] as? String else { return replyHandler(nil, "key fehlt") }
            Keychain.remove(k); replyHandler(["ok": true], nil)
        case "print": main?.printPage(); replyHandler(["ok": true], nil)
        case "open":
            if Exam.shared.active { return replyHandler(nil, "in der Prüfung nicht möglich") }
            if let s = args["url"] as? String, let u = URL(string: s), ["http", "https"].contains(u.scheme ?? "") { UIApplication.shared.open(u) }
            replyHandler(["ok": true], nil)
        default: replyHandler(nil, "unbekannt: \(cmd)")
        }
    }

    /// Ereignis an die Seite im Hauptfenster
    func emit(_ detail: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: detail), let json = String(data: data, encoding: .utf8) else { return }
        main?.webView.evaluateJavaScript("window.dispatchEvent(new CustomEvent('pfnative',{detail:\(json)}))")
    }
}

/// Kleine Werte (z. B. Schlüssel-Sicherungen) im Schlüsselbund des iPads – bleiben, auch wenn Website-Daten gelöscht werden
enum Keychain {
    private static let service = Bundle.main.bundleIdentifier ?? "de.pandapy"
    private static func q(_ k: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: k]
    }
    static func set(_ k: String, _ v: String) -> Bool {
        SecItemDelete(q(k) as CFDictionary)
        var a = q(k)
        a[kSecValueData as String] = Data(v.utf8)
        a[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly // nie in Backups oder auf andere Geräte
        return SecItemAdd(a as CFDictionary, nil) == errSecSuccess
    }
    static func get(_ k: String) -> String? {
        var a = q(k); a[kSecReturnData as String] = true; a[kSecMatchLimit as String] = kSecMatchLimitOne
        var out: AnyObject?
        guard SecItemCopyMatching(a as CFDictionary, &out) == errSecSuccess, let d = out as? Data else { return nil }
        return String(data: d, encoding: .utf8)
    }
    static func remove(_ k: String) { SecItemDelete(q(k) as CFDictionary) }
}
