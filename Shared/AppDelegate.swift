import UIKit

/// Gemeinsamer Einstieg beider Apps. Welche Seite geladen wird, steht in der Info.plist (PFStartURL).
@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        true
    }

    func application(_ application: UIApplication,
                     configurationForConnecting connectingSceneSession: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Zweiter Bildschirm (AirPlay oder Kabel): eigene Szene mit eigenem Inhalt statt Spiegelung
        if connectingSceneSession.role == .windowExternalDisplayNonInteractive {
            let c = UISceneConfiguration(name: "Extern", sessionRole: connectingSceneSession.role)
            c.delegateClass = ExternalSceneDelegate.self
            return c
        }
        let c = UISceneConfiguration(name: "Haupt", sessionRole: connectingSceneSession.role)
        c.delegateClass = SceneDelegate.self
        return c
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options connectionOptions: UIScene.ConnectionOptions) {
        guard let ws = scene as? UIWindowScene else { return }
        let w = UIWindow(windowScene: ws)
        let vc = WebAppViewController(startURL: AppConfig.startURL)
        Bridge.shared.main = vc
        w.rootViewController = vc
        w.makeKeyAndVisible()
        window = w
        // Start über einen Link (z. B. Kärtchen-QR mit Universal Link / eigenem Schema)
        if let url = connectionOptions.urlContexts.first?.url { vc.open(deepLink: url) }
    }

    func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) {
        if let url = URLContexts.first?.url { (window?.rootViewController as? WebAppViewController)?.open(deepLink: url) }
    }
}

enum AppConfig {
    static func string(_ key: String) -> String? { Bundle.main.object(forInfoDictionaryKey: key) as? String }
    static var startURL: URL {
        let live = URL(string: string("PFStartURL") ?? "https://probe.pandapy.de/")!
        guard testInstance, var c = URLComponents(url: live, resolvingAgainstBaseURL: false) else { return live }
        c.host = "coach.pandapy.de"
        return c.url ?? live
    }
    /// Testinstanz statt echter Seite: Link „pathfinder://testinstanz“ bzw. „probe://testinstanz“ (zurück: „…://live“).
    /// Nur in Entwickler- und TestFlight-Fassungen, nie in der App aus dem Store.
    static var testInstance: Bool { isTestBuild && UserDefaults.standard.bool(forKey: "pf.testinstanz") }
    static var isTestBuild: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
    static func switchInstance(_ url: URL) -> Bool {
        guard isTestBuild, url.scheme == appName, let h = url.host, ["testinstanz", "live"].contains(h) else { return false }
        UserDefaults.standard.set(h == "testinstanz", forKey: "pf.testinstanz")
        return true
    }
    static var appName: String { string("PFAppName") ?? "probe" }
    static var version: String { string("CFBundleShortVersionString") ?? "0" }
    /// Hosts, die in der App bleiben (alles andere öffnet Safari)
    static var allowedHosts: [String] { (Bundle.main.object(forInfoDictionaryKey: "PFAllowedHosts") as? [String]) ?? ["pandapy.de"] }
    static func isAllowed(_ url: URL?) -> Bool {
        guard let h = url?.host?.lowercased() else { return false }
        return allowedHosts.contains { h == $0 || h.hasSuffix("." + $0) }
    }
}
