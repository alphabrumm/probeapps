import SwiftUI
import UIKit

/// Swift-Playgrounds-Fassung von pathfinder (erzeugt von tools/playgrounds.sh)
@main
struct PFApp: App {
    @UIApplicationDelegateAdaptor(PFAppDelegate.self) var delegate
    var body: some Scene {
        WindowGroup { WebAppView().ignoresSafeArea() }
    }
}

struct WebAppView: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> WebAppViewController {
        let vc = WebAppViewController(startURL: AppConfig.startURL)
        Bridge.shared.main = vc
        return vc
    }
    func updateUIViewController(_ vc: WebAppViewController, context: Context) {}
}

final class PFAppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let c = UISceneConfiguration(name: nil, sessionRole: session.role)
        // Zweiter Bildschirm (AirPlay/Kabel) mit eigenem Inhalt
        if session.role == .windowExternalDisplayNonInteractive { c.delegateClass = ExternalSceneDelegate.self }
        return c
    }
}

enum AppConfig {
    static let startURL = URL(string: "https://probe.pandapy.de/play.html")!
    static let appName = "pathfinder"
    static let version = "0.1.0"
    static let allowedHosts = ["pandapy.de", "bycs.de", "mebis.bycs.de"]
    static func isAllowed(_ url: URL?) -> Bool {
        guard let h = url?.host?.lowercased() else { return false }
        return allowedHosts.contains { h == $0 || h.hasSuffix("." + $0) }
    }
}
