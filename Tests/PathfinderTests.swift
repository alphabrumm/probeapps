import XCTest
import WebKit
@testable import pathfinder

/// Läuft auf einem simulierten iPad:  Actions › Testen  (oder in Xcode ⌘U, Schema „Pathfinder“)
final class GrantTests: XCTestCase {
    private func u(_ s: String) -> URL { URL(string: s)! }

    func testNurDieseSeite() {
        let g = WebGrant(home: u("https://de.wikipedia.org/wiki/Mars"), scope: .page)
        XCTAssertTrue(g.allows(u("https://de.wikipedia.org/wiki/Mars")))
        XCTAssertTrue(g.allows(u("https://de.wikipedia.org/wiki/Mars#Atmosph")))
        XCTAssertFalse(g.allows(u("https://de.wikipedia.org/wiki/Venus")))
        XCTAssertFalse(g.allows(u("https://de.wikipedia.org/")))
        XCTAssertFalse(g.allows(u("https://de.wikipedia.org/wiki/Mars?action=edit")))
        XCTAssertFalse(g.allows(u("http://de.wikipedia.org/wiki/Mars")))
    }

    func testGanzeWebsite() {
        let g = WebGrant(home: u("https://www.leifiphysik.de/mechanik"), scope: .site)
        XCTAssertTrue(g.allows(u("https://www.leifiphysik.de/optik?x=1")))
        XCTAssertTrue(g.allows(u("https://static.leifiphysik.de/a")))
        XCTAssertFalse(g.allows(u("https://boeseleifiphysik.de/")))
        XCTAssertFalse(g.allows(u("https://leifiphysik.de.example.com/")))
        XCTAssertFalse(g.allows(u("https://example.com/?u=www.leifiphysik.de")))
    }

    func testAdressen() {
        XCTAssertEqual(WebGrant.clean("http://example.com/a")?.absoluteString, "https://example.com/a")
        for s in ["javascript:alert(1)", "file:///etc/passwd", "https://a:b@example.com", "https://localhost/", "", "pathfinder://x"] { XCTAssertNil(WebGrant.clean(s), s) }
    }
}

final class PanelTests: XCTestCase {
    private var vc: WebAppViewController { Bridge.shared.main! }

    private func wait(_ s: TimeInterval) { let e = expectation(description: "warten"); DispatchQueue.main.asyncAfter(deadline: .now() + s) { e.fulfill() }; wait(for: [e], timeout: s + 10) }
    private func web(_ v: UIView) -> WKWebView? { (v as? WKWebView) ?? v.subviews.lazy.compactMap { self.web($0) }.first }
    private func shot(_ name: String) {
        guard let w = vc.view.window else { return }
        let f = UIGraphicsImageRendererFormat(); f.scale = 0.6
        let img = UIGraphicsImageRenderer(bounds: w.bounds, format: f).image { _ in w.drawHierarchy(in: w.bounds, afterScreenUpdates: true) }
        if let d = img.jpegData(compressionQuality: 0.4) { print("SHOT \(name) \(d.base64EncodedString())") }
    }

    func testFensterUndSperre() throws {
        wait(4) // Startseite
        vc.openPanel(grant: WebGrant(home: URL(string: "https://example.com/")!, scope: .page), title: "Testseite", left: false, group: "t1")
        wait(6)
        let p = try XCTUnwrap(vc.panel), w = try XCTUnwrap(web(p.view))
        XCTAssertEqual(w.url?.host, "example.com")
        XCTAssertFalse(p.view.frame.intersects(vc.webView.frame.insetBy(dx: 1, dy: 1)), "Website und Lernpfad überdecken sich")
        shot("offen")

        // quer: nebeneinander, beide volle Höhe
        let w0 = vc.view.window!.frame; vc.view.window!.frame = CGRect(x: 0, y: 0, width: max(w0.width, w0.height), height: min(w0.width, w0.height)); wait(3)
        if vc.view.bounds.width > vc.view.bounds.height {
            XCTAssertEqual(p.view.frame.height, vc.view.bounds.height); XCTAssertEqual(p.view.frame.minX, vc.webView.frame.maxX)
            shot("quer")
        }
        vc.view.window!.frame = w0; wait(2)

        // keine Brücke für fremde Seiten
        let e = expectation(description: "js")
        w.evaluateJavaScript("typeof window.pfNative + ' ' + !!(window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.pfNative)") { r, _ in
            XCTAssertEqual(r as? String, "undefined false"); e.fulfill() }
        wait(for: [e], timeout: 5)

        // andere Adresse: gesperrt – per Link wie per Adresswechsel ohne Neuladen
        w.evaluateJavaScript("location.href='https://www.iana.org/help/example-domains'")
        wait(2); XCTAssertEqual(w.url?.host, "example.com"); shot("gesperrt")
        w.evaluateJavaScript("history.pushState({}, '', '/andere-seite')")
        wait(4); XCTAssertEqual(w.url?.path, "/")

        vc.closePanel(clear: true)
        XCTAssertNil(vc.panel); XCTAssertEqual(vc.webView.frame, vc.view.bounds)
    }

    /// Wartet, bis die Startseite geladen ist und die Brücke kennt
    private func brueckeBereit() -> Bool {
        for _ in 0..<40 {
            var ok = false; let e = expectation(description: "bereit")
            vc.webView.evaluateJavaScript("location.host + ' ' + typeof (window.pfNative && window.pfNative.call)") { r, _ in ok = (r as? String) == "probe.pandapy.de function"; e.fulfill() }
            wait(for: [e], timeout: 10); if ok { return true }; wait(1)
        }
        return false
    }

    func testBruecke() throws {
        XCTAssertTrue(brueckeBereit(), "window.pfNative fehlt auf der Startseite")
        // erst ein Befehl ohne Fenster, dann das Öffnen: beide müssen der Seite antworten
        for (js, want) in [("return (await window.pfNative.call('screen.state')).connected", false),
                           ("return (await window.pfNative.call('focus.watch', {url:'api.php', body:{a:'x'}})).watching", true),
                           ("return (await window.pfNative.call('web.open', {url:'https://example.com', title:'x', scope:'seite', group:'g'})).open", true)] {
            let e = expectation(description: js); let t = Date()
            vc.webView.callAsyncJavaScript(js, arguments: [:], in: nil, in: .page) { r in
                print("Test Case Antwort nach \(String(format: "%.1f", Date().timeIntervalSince(t))) s: \(r)")
                if case .success(let v) = r { XCTAssertEqual(v as? Bool, want) } else { XCTFail("\(r)") }
                e.fulfill()
            }
            wait(for: [e], timeout: 60)
        }
        FocusWatch.shared.clear()
        XCTAssertNotNil(vc.panel)
        vc.webView.reload(); wait(5)
        XCTAssertNil(vc.panel, "nach dem Seitenwechsel bleibt keine Website offen")
    }

    func testFokus() {
        URLProtocol.registerClass(Catch.self); defer { URLProtocol.unregisterClass(Catch.self); FocusWatch.shared.clear() }
        let page = URL(string: "https://probe.pandapy.de/play.html")!
        XCTAssertFalse(FocusWatch.shared.watch(url: "https://example.com/api.php", body: [:], page: page), "fremder Server")
        XCTAssertTrue(FocusWatch.shared.watch(url: "api.php", body: ["a": "ut_fokus", "unit": 7], page: page))
        let c = NotificationCenter.default
        c.post(name: UIApplication.didEnterBackgroundNotification, object: nil); wait(1)
        c.post(name: UIApplication.willEnterForegroundNotification, object: nil); wait(4)
        XCTAssertEqual(Catch.urls, [], "kurz weg zählt nicht")
        c.post(name: UIApplication.didEnterBackgroundNotification, object: nil); wait(5)
        XCTAssertEqual(Catch.urls, ["https://probe.pandapy.de/api.php"])
    }
}

/// Fängt nur die Fokus-Meldung ab, damit der Test nie den echten Server anspricht
final class Catch: URLProtocol {
    static var urls: [String] = []
    override class func canInit(with r: URLRequest) -> Bool { r.url?.lastPathComponent == "api.php" }
    override class func canonicalRequest(for r: URLRequest) -> URLRequest { r }
    override func startLoading() {
        let s = request.url!.absoluteString; DispatchQueue.main.async { Catch.urls.append(s) }
        client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: 200, httpVersion: nil, headerFields: nil)!, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
