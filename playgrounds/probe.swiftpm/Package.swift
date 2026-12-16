// swift-tools-version: 5.9
// Swift-Playgrounds-App probe (erzeugt von tools/playgrounds.sh)
import PackageDescription
import AppleProductTypes

let package = Package(
    name: "probe",
    platforms: [.iOS("16.0")],
    products: [
        .iOSApplication(
            name: "probe",
            targets: ["AppModule"],
            bundleIdentifier: "de.pandapy.probe",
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
