# App Store: alles zum Einreichen

Stand 15.12.2026 · Felder in der Reihenfolge von App Store Connect. **Gelb markiert in den Webseiten / `[…]` hier = von dir ergänzen.**

## 0. Einmalig vorbereiten

| Was | Wo | Hinweis |
|---|---|---|
| Developer Program bezahlen | developer.apple.com › Account › Enroll | als Einzelperson; dein Name erscheint als Anbieter |
| Free-Apps-Vereinbarung | App Store Connect › Business | für kostenlose Apps genügt sie |
| EU-Händlerstatus (DSA) | App Store Connect › Business › Compliance | kostenlose Schul-Apps ohne Geschäftsabsicht: voraussichtlich **„kein Händler“** (rechtlich selbst prüfen; als Händler würden Adresse, Telefon, E-Mail öffentlich) |
| Prüfungssperre beantragen | https://developer.apple.com/contact/request/automatic-assessment-configuration/ (mit dem Konto, das das Developer-Programm bezahlt hat) | Begründung: siehe Abschnitt 6. Kann Wochen dauern; ohne Antwort nachhaken über Developer › Contact Us › Development and Technical › Entitlements. Die Apps können bis dahin ohne Sperre eingereicht werden |
| Datenschutz-URL | `https://probe.pandapy.de/datenschutz-apps.html` | Lücken (Schule, Anschrift, DSB, Webspace) füllen, dann „Go FTP“ |
| Support-URL | `https://probe.pandapy.de/hilfe-apps.html` | Kontakt-Lücke füllen |
| Organisations-ID der Schule | Apple School Manager › Einstellungen › Organisationsinfo | für „Custom App“ |

### API-Schlüssel für den Upload aus GitHub (einmalig, ca. 5 Minuten)
1. App Store Connect › Benutzer und Zugriff › **Integrationen** › App Store Connect API › Team-Schlüssel › ＋
2. Name `GitHub probeapps`, Zugriff **Admin** (nötig für die Cloud-Signierung) › Erzeugen
3. `.p8` herunterladen (geht nur einmal!), **Key ID** und oben **Issuer ID** notieren
4. Team-ID: developer.apple.com › Account › Membership details › Team ID
5. GitHub › probeapps › Settings › Secrets and variables › Actions › New repository secret:
   `ASC_KEY_ID`, `ASC_ISSUER_ID`, `APPLE_TEAM_ID` und `ASC_KEY_P8` (kompletter Inhalt der .p8-Datei inkl. `-----BEGIN…`)
6. Danach: Actions › „Hochladen zu App Store Connect“ › Run workflow › „beide“. Nach 10–30 min liegt der Build in TestFlight.

## 1. App anlegen (je App: App Store Connect › Apps › ＋ › Neue App)

| Feld | pathfinder | probe |
|---|---|---|
| Plattform | iOS | iOS |
| Name (≤ 30, muss im Store einmalig sein) | `pathfinder – Lernpfade` | `probe – Unterricht & Prüfung` |
| Primärsprache | Deutsch | Deutsch |
| Bundle-ID | `de.pandapy.pathfinder` | `de.pandapy.probe` |
| SKU | `pathfinder-ipad` | `probe-ipad` |
| Benutzerzugriff | Uneingeschränkt | Uneingeschränkt |

Ist ein Name schon vergeben, Ausweichen: `pathfinder Schule`, `probe Schule`. Auf dem Home-Bildschirm steht ohnehin nur „pathfinder“ bzw. „probe“.

## 2. App-Informationen

| Feld | pathfinder | probe |
|---|---|---|
| Untertitel (≤ 30) | `Lernpfade für den Unterricht` | `Kurse, Prüfungen, Coaching` |
| Kategorie | Bildung (2.: Produktivität) | Bildung (2.: Produktivität) |
| Inhaltsrechte | enthält keine Inhalte Dritter | enthält keine Inhalte Dritter |
| Datenschutz-URL | siehe oben | siehe oben |

**Altersfreigabe** (Fragebogen): überall „Nein/keine“ – außer
- *Uneingeschränkter Webzugriff*: **Nein** (keine Adresszeile; die App zeigt probe und einzelne Websites, die die Lehrkraft im Lernpfad freigegeben hat, alles andere ist gesperrt)
- *Nutzergenerierte Inhalte / Nachrichten*: pathfinder **Ja** (KollaBoard: Kinder sehen Kärtchen der Mitschüler im Kurs, Lehrkraft moderiert und löscht), probe **Ja** (Mitteilungen der Lehrkraft)
→ Ergebnis voraussichtlich 4+ bzw. 9+; beides passt für die Schule.

**Exportbestimmungen (Verschlüsselung):** „Nur Verschlüsselung, die im Betriebssystem von Apple enthalten ist“ → befreit. In der App ist `ITSAppUsesNonExemptEncryption = NO` gesetzt, die Frage entfällt dann.

## 3. App-Datenschutz („Nährwerttabelle“)

Grundlage: Datenschutz-Landkarte. Nach Apples Regeln müssen **Ende-zu-Ende-verschlüsselte Daten nicht angegeben werden** (Namen, Antworten, Notizen, Coaching, Fotos von Lösungen sind verschlüsselt). Anzugeben ist, was der Server pseudonym/im Klartext kennt:

| Datentyp | pathfinder | probe | Zweck | mit Identität verknüpft | Tracking |
|---|---|---|---|---|---|
| Kennungen › Benutzer-ID | ✓ (Kurs-/Geräte-Kennung, ByCS-Prüfwert) | ✓ (Kürzel der Lehrkraft) | App-Funktionalität | Ja | Nein |
| Nutzungsdaten › Produktinteraktion | ✓ (Fortschritt, Abgabe-Status, Fokus-Zeitpunkte) | – | App-Funktionalität | Ja | Nein |
| Kontaktinfos › Name | – | – (Namen nur verschlüsselt) | – | – | – |
| Diagnose / Werbung / Ortung | – | – | – | – | – |

„Daten werden zum Tracking verwendet“: **Nein**. Keine Drittanbieter-SDKs.

## 4. Store-Texte

### pathfinder
**Werbetext (≤ 170):**
Lernpfade, Challenges und Prüfungen aus dem Unterricht – verschlüsselt, ohne Werbung und ohne eigenes Konto. Für die iPads unserer Schule.

**Beschreibung:**
pathfinder ist die Schüler-App der Lernplattform probe.

• Lernpfade und Challenges aus dem Unterricht Schritt für Schritt bearbeiten
• Kurs einmal per QR-Code koppeln oder über ByCS anmelden – kein eigenes Konto nötig
• Briefkasten: freigegebene Auswertungen und Mitteilungen der Lehrkraft
• Prüfungen im Unterricht – das iPad wird während der Prüfung gesperrt (keine anderen Apps, keine Mitteilungen)
• Programmieren, Tabellen und mehr direkt im Lernpfad

Datenschutz steht an erster Stelle: Antworten und Namen werden schon auf dem iPad verschlüsselt, der Server sieht sie nie im Klartext. Keine Werbung, kein Tracking, keine KI-Auswertung.

Die App ist für Schulen gedacht, die probe nutzen.

**Stichwörter (≤ 100 Bytes):** `Schule,Lernpfad,Unterricht,Prüfung,Gymnasium,iPad,ByCS,Challenge,Lernen`

### probe
**Werbetext:**
Kurse, Prüfungen, Unterricht und Lerncoaching für Lehrkräfte – mit Ende-zu-Ende-Verschlüsselung und Präsentation aufs Board ohne Kabel.

**Beschreibung:**
probe ist die Lehrkräfte-App der gleichnamigen Lernplattform.

• Digitale Prüfungen vorbereiten, durchführen, korrigieren und archivieren
• Unterricht: Lernpfade starten und live sehen, wie weit die Klasse ist
• Lerncoaching: Selbstreflexion der Kinder und Gesprächsnotizen nebeneinander
• SOL, Umfragen, Notizen
• Presi: Präsentationen per AirPlay auf dem Board in voller Größe, das iPad wird zur Steuerung

Alle Schülernamen und Inhalte werden auf deinem Gerät verschlüsselt. Keine Werbung, kein Tracking, keine KI-Auswertung von Antworten oder Notizen.

Die App ist für Lehrkräfte an Schulen, die probe nutzen. Ohne Konto: „Demo-Modus starten“ auf der Anmeldeseite.

**Stichwörter:** `Lehrkraft,Prüfung,Schule,Coaching,Unterricht,Noten,Gymnasium,Lernpfad,Board,AirPlay`

## 5. Hinweise für die Prüfung (App Review Information)

**Kontakt:** dein Name, Telefon, E-Mail.
**Anmeldung erforderlich:** probe → *kein Demo-Konto nötig* (Häkchen „Anmeldung erforderlich“ aus), pathfinder → Code unten.

**probe – Notes:**
> probe is a school platform for teachers (Bavaria, Germany). No account is needed for review: on the login screen tap "Demo-Modus starten" (demo mode, sample data, deleted automatically after a few hours). Then e.g. open "Prüfungen" (exams), "Coaching" or "Unterricht". Native features beyond the website: Automatic Assessment Configuration (exam lock for students' devices), external display/AirPlay presentation (Presi module shows content on the second screen while the iPad acts as remote), keychain backup of device keys, printing. The app displays the school's own domain; other links open in Safari.

**pathfinder – Notes:**
> pathfinder is the student app of the school platform probe. Students link a course by scanning a QR code. For review, please open this link on the device or enter the code in the app: [Kopplungs-Link eines Kurses „App-Review“ – in probe › Unterricht anlegen, 2–3 Lernpfade hinein]. During exams the app uses Automatic Assessment Configuration to lock the iPad. Learning paths may contain a website the teacher has approved: it opens in a panel next to the task, without an address bar, and navigation is limited to the approved page or domain. No ads, no tracking.

## 6. Antrag Prüfungssperre (Automatic Assessment Configuration)

> We are a secondary school (Gymnasium) in Bavaria, Germany. Our apps "pathfinder" (students) and "probe" (teachers) run our own exam platform. Students write graded classroom exams on school-managed iPads. We need Automatic Assessment Configuration so that, while an exam is running, the student cannot switch apps, receive notifications, take screenshots or use dictation/predictive text. The session starts when the exam starts and ends with submission. Distribution: Custom App via Apple School Manager to our school only. Bundle IDs: de.pandapy.pathfinder, de.pandapy.probe.

Nach Freigabe: in `Pathfinder/Pathfinder.entitlements` den Block einkommentieren, in developer.apple.com › Identifiers die Fähigkeit aktivieren, neuen Build hochladen.

## 7. Verteilung als Custom App

1. App Store Connect › App › **Preise und Verfügbarkeit** › Preis 0 › Verfügbarkeit: **Private Verfügbarkeit (Custom App)** › Organisations-ID eintragen.
2. Version einreichen. Nach Freigabe erscheint die App in **Apple School Manager › Apps und Bücher** (Suche nach Namen) › Lizenzen holen (kostenlos).
3. MDM: App den Geräte-Gruppen zuweisen (geteilte iPads 5–7: gerätebasiert).

## 8. Screenshots

Fertig in `docs/screenshots/` (aus der Demo, mit Beispieldaten, ohne Transparenz):
- `probe/` – 5 Bilder **quer 2752 × 2064**: Prüfungen, Coachinggespräch, Coaching-Klasse, Auswertung, Unterricht
- `pathfinder/` – 3 Bilder **hochkant 2064 × 2752**: Lernpfad, Aufgaben, Abgeben

In App Store Connect › Version › „iPad 13-Zoll-Display“ in dieser Reihenfolge hineinziehen. Hinweis: aufgenommen in einer Testumgebung,
die Schriftart kann minimal von echten iPads abweichen – wer will, ersetzt sie später durch Bildschirmfotos vom iPad Pro 13".
