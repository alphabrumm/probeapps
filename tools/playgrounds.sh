#!/bin/bash
# Erzeugt aus Shared/ die Swift-Playgrounds-Fassungen  playgrounds/pathfinder.swiftpm  und  playgrounds/probe.swiftpm.
# Nach Änderungen in Shared/ erneut ausführen:  ./tools/playgrounds.sh
# Unterschiede zu Xcode: SwiftUI-Einstieg statt AppDelegate/Info.plist, keine Prüfungssperre (Sonderberechtigung),
# kein eigenes Link-Schema. Alles andere (Brücke, Dialoge, Drucken, Kamera, zweiter Bildschirm, Schlüsselbund) ist gleich.
set -e
cd "$(dirname "$0")/.."
make() { # name bundle start appdir icon
  local name=$1 bundle=$2 start=$3 dir=$4
  local out="playgrounds/$name.swiftpm"
  rm -rf "$out"; mkdir -p "$out"
  for f in Bridge Exam ExternalScreen Focus WebAppViewController WebPanel; do
    { echo "// automatisch kopiert aus Shared/$f.swift – dort ändern, dann tools/playgrounds.sh"; cat "Shared/$f.swift"; } > "$out/$f.swift"
  done
  mkdir -p "$out/Assets.xcassets/AppIcon.appiconset"
  cp "$dir/Assets.xcassets/Contents.json" "$out/Assets.xcassets/"
  cp "$dir/Assets.xcassets/AppIcon.appiconset/"* "$out/Assets.xcassets/AppIcon.appiconset/"
  cat > "$out/App.swift" <<EOF
import SwiftUI
import UIKit

/// Swift-Playgrounds-Fassung von $name (erzeugt von tools/playgrounds.sh)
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
    /// Zum Testen auf true stellen: lädt die Testinstanz (coach.pandapy.de) statt der echten Seite
    static let testinstanz = false
    static let startURL = URL(string: testinstanz ? "$start".replacingOccurrences(of: "probe.pandapy.de", with: "coach.pandapy.de") : "$start")!
    static let appName = "$name"
    static let version = "0.1.0"
    static let allowedHosts = ["pandapy.de", "bycs.de", "mebis.bycs.de"]
    static func switchInstance(_ url: URL) -> Bool { false } // hier über „testinstanz“ oben
    static func isAllowed(_ url: URL?) -> Bool {
        guard let h = url?.host?.lowercased() else { return false }
        return allowedHosts.contains { h == \$0 || h.hasSuffix("." + \$0) }
    }
}
EOF
  cat > "$out/Package.swift" <<EOF
// swift-tools-version: 5.9
// Swift-Playgrounds-App $name (erzeugt von tools/playgrounds.sh)
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "$name",
    platforms: [.iOS("16.0")],
    products: [
        .iOSApplication(
            name: "$name",
            targets: ["AppModule"],
            bundleIdentifier: "$bundle",
            teamIdentifier: "",
            displayVersion: "0.1.0",
            bundleVersion: "1",
            appIcon: .asset("AppIcon"),
            accentColor: .presetColor(.purple),
            supportedDeviceFamilies: [.pad],
            supportedInterfaceOrientations: [.portrait, .landscapeRight, .landscapeLeft, .portraitUpsideDown(.when(deviceFamilies: [.pad]))],
            capabilities: [
                .camera(purposeString: "Zum Scannen von QR-Codes (Kurs koppeln, Coaching-Kärtchen) und für Fotos von Lösungen."),
                .microphone(purposeString: "Für Tonaufnahmen in Aufgaben und Apps, z. B. im Podcast-Studio.")
            ],
            appCategory: .education
        )
    ],
    targets: [
        .executableTarget(name: "AppModule", path: ".")
    ]
)
EOF
  echo "✓ $out"
}
make pathfinder de.pandapy.pathfinder https://probe.pandapy.de/play.html Pathfinder
make probe de.pandapy.probe https://probe.pandapy.de/ Probe
