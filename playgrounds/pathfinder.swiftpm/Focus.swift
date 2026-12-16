// automatisch kopiert aus Shared/Focus.swift – dort ändern, dann tools/playgrounds.sh
import UIKit

/// Meldet probe, dass das Kind die App verlassen hat. Die Seite gibt den fertigen Aufruf vorher mit (`focus.watch`),
/// weil iPadOS die Webseite im Hintergrund sofort anhält – die App selbst bekommt dafür noch ein paar Sekunden.
/// Übertragen wird nur der Aufruf der Seite (Einheit, Zeitpunkt beim Server) – keine Website, keine andere App.
final class FocusWatch {
    static let shared = FocusWatch()
    /// Kürzer weg als das zählt nicht (versehentliches Wischen)
    private let grace: TimeInterval = 3
    private var request: URLRequest?
    private var task: UIBackgroundTaskIdentifier = .invalid
    private var pending: DispatchWorkItem?

    private init() {
        let c = NotificationCenter.default
        c.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in self?.left() }
        c.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in self?.back() }
    }

    /// Nur an den Server, von dem die Seite selbst kommt
    func watch(url: String, body: [String: Any], page: URL?) -> Bool {
        guard let page = page, let u = URL(string: url, relativeTo: page)?.absoluteURL, u.scheme == "https", u.host == page.host, AppConfig.isAllowed(u),
              let data = try? JSONSerialization.data(withJSONObject: body) else { return false }
        var r = URLRequest(url: u, timeoutInterval: 10)
        r.httpMethod = "POST"
        r.setValue("application/json", forHTTPHeaderField: "Content-Type")
        r.httpBody = data
        request = r
        return true
    }

    func clear() { request = nil; pending?.cancel(); pending = nil }

    private func left() {
        guard let r = request else { return }
        end()
        task = UIApplication.shared.beginBackgroundTask(withName: "Fokus melden") { [weak self] in self?.end() }
        let w = DispatchWorkItem { [weak self] in
            self?.pending = nil
            URLSession.shared.dataTask(with: r) { _, _, _ in DispatchQueue.main.async { self?.end() } }.resume()
        }
        pending = w
        DispatchQueue.main.asyncAfter(deadline: .now() + grace, execute: w)
    }

    private func back() { if pending != nil { pending?.cancel(); pending = nil; end() } }

    private func end() { if task != .invalid { UIApplication.shared.endBackgroundTask(task); task = .invalid } }
}
