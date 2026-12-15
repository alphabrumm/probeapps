// automatisch kopiert aus Shared/Exam.swift – dort ändern, dann tools/playgrounds.sh
import Foundation
import AutomaticAssessmentConfiguration

/// Prüfungssperre über Apples „Automatic Assessment Configuration“:
/// solange aktiv, sind andere Apps, App-Wechsel, Mitteilungen, Bildschirmfotos, Diktat, Tastatur-Vorschläge usw. gesperrt.
/// Braucht die Berechtigung com.apple.developer.automatic-assessment-configuration (bei Apple beantragen, siehe README).
final class Exam: NSObject, AEAssessmentSessionDelegate {
    static let shared = Exam()
    static var available: Bool { if #available(iOS 13.4, *) { return true } else { return false } }

    private var session: AEAssessmentSession?
    private var pendingStart: ((Bool, String?) -> Void)?
    private var pendingStop: (() -> Void)?
    var active: Bool { session?.isActive ?? false }

    func start(_ done: @escaping (Bool, String?) -> Void) {
        if active { return done(true, nil) }
        let cfg = AEAssessmentConfiguration()
        let s = AEAssessmentSession(configuration: cfg)
        s.delegate = self
        session = s
        pendingStart = done
        s.begin()
    }

    func stop(_ done: @escaping () -> Void) {
        guard let s = session, s.isActive else { return done() }
        pendingStop = done
        s.end()
    }

    // MARK: AEAssessmentSessionDelegate

    func assessmentSessionDidBegin(_ session: AEAssessmentSession) {
        pendingStart?(true, nil); pendingStart = nil
        Bridge.shared.emit(["type": "exam", "active": true])
    }

    func assessmentSession(_ session: AEAssessmentSession, failedToBeginWithError error: Error) {
        pendingStart?(false, error.localizedDescription); pendingStart = nil
        self.session = nil
        Bridge.shared.emit(["type": "exam", "active": false, "error": error.localizedDescription])
    }

    func assessmentSession(_ session: AEAssessmentSession, wasInterruptedWithError error: Error) {
        // z. B. Gerät gesperrt oder Sperre von außen beendet: Seite informieren (probe vermerkt einen Fokus-Verlust)
        Bridge.shared.emit(["type": "exam", "active": false, "interrupted": true, "error": error.localizedDescription])
        session.end()
    }

    func assessmentSessionDidEnd(_ session: AEAssessmentSession) {
        pendingStop?(); pendingStop = nil
        self.session = nil
        Bridge.shared.emit(["type": "exam", "active": false])
    }
}
