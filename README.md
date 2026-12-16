# probeapps – iPad-Apps für probe und pathfinder

Zwei schlanke iPadOS-Apps, die die WebApps zeigen und das ergänzen, was Safari nicht kann.

| App | Bundle-ID | startet mit |
|---|---|---|
| pathfinder | `de.pandapy.pathfinder` | https://probe.pandapy.de/play.html |
| probe | `de.pandapy.probe` | https://probe.pandapy.de/ |

Beide teilen sich den Code in `Shared/`; Unterschiede stehen nur in `Pathfinder/Info.plist` bzw. `Probe/Info.plist`
(`PFStartURL`, `PFAllowedHosts`, Name). Nur iPad (`TARGETED_DEVICE_FAMILY = 2`), ab iPadOS 16.

## Was die Apps können (Brücke `window.pfNative`)

Die Webseite erkennt die App an `window.pfNative` (und am User-Agent `pfApp/…`). Im Browser fehlt es – dort läuft alles wie bisher.

| Befehl | Wirkung |
|---|---|
| `pfNative.call('exam.start')` / `'exam.stop'` / `'exam.state'` | Prüfungssperre (Apple *Automatic Assessment Configuration*): keine anderen Apps, kein App-Wechsel, keine Mitteilungen, keine Bildschirmfotos |
| `pfNative.call('screen.state')` | ist ein zweiter Bildschirm (AirPlay/Kabel) verbunden? |
| `pfNative.call('screen.show', { url })` oder `{ html }` | eigene Seite auf dem zweiten Bildschirm statt Spiegelung (z. B. Presi in 16:9) |
| `pfNative.call('screen.send', {...})` | Nachricht an die Seite auf dem zweiten Bildschirm (dort Ereignis `pfscreen`) |
| `pfNative.call('store.set', { key, value })` / `'store.get'` / `'store.remove'` | kleine Werte im Schlüsselbund (nur dieses Gerät, nicht im Backup) |
| `pfNative.call('web.open', { url, title, scope, side, group })` / `'web.close'` | freigegebene Website neben der Seite (Baustein „Website“). `scope`: `seite` = nur diese Adresse, `website` = alles unter dieser Domain. Ohne Adresszeile, ohne Brücke, Cookies nur im Arbeitsspeicher je `group`; in der Prüfung gesperrt |
| `pfNative.call('focus.watch', { url, body })` / `'focus.clear'` | diesen Aufruf (nur eigener Server) sendet die App selbst, wenn sie länger als 3 Sekunden im Hintergrund ist |
| `pfNative.call('print')` | Drucken (auch `window.print()` ist umgeleitet) |
| `pfNative.call('open', { url })` | Link in Safari öffnen (in der Prüfung gesperrt) |

Ereignisse an die Seite: `window.addEventListener('pfnative', e => e.detail)` mit `{ type: 'exam', active, interrupted? }`
`{ type: 'screen', connected, width?, height? }` und `{ type: 'web', open: false }` (Website geschlossen).
Nach jedem Seitenwechsel sind Website und Fokus-Meldung aus – die neue Seite meldet sich selbst an.

Außerdem: dauerhafte Website-Daten, `alert`/`confirm`/`prompt` als iPad-Dialoge, Kamera für eigene Seiten,
Downloads über das Teilen-Menü, fremde Links öffnen Safari (in der Prüfung gar nicht), Links `probe://c.html?c=…`
bzw. `pathfinder://…` öffnen die passende Seite. Die Brücke gibt es nur im Hauptrahmen eigener Seiten
(`PFAllowedHosts`) – eingebettete Apps und Präsentationen erreichen sie nicht.

## Bauen

- **GitHub:** jeder Push mit Änderungen am App-Code baut beide Apps für den Simulator (privates Repo: macOS-Minuten zählen zehnfach, deshalb nicht bei reinen Text-Änderungen) (`.github/workflows/build.yml`) – nur Prüfung, ob alles kompiliert.
- **Mac:** `brew install xcodegen`, dann im Ordner `xcodegen generate` und `iPadApps.xcodeproj` öffnen.
  Unter *Signing & Capabilities* das eigene Team wählen, iPad anschließen, Schema „Pathfinder“ oder „Probe“ starten.
  `iPadApps.xcodeproj` wird nicht eingecheckt – immer aus `project.yml` erzeugen.
- **TestFlight:** Product › Archive › Distribute App › App Store Connect (bezahltes Developer-Konto nötig).

## Swift Playgrounds (ohne Mac)

`playgrounds/pathfinder.swiftpm` und `playgrounds/probe.swiftpm` lassen sich in **Swift Playgrounds auf dem iPad** öffnen
(z. B. über die Dateien-App oder iCloud Drive), dort starten und sogar zu App Store Connect hochladen.
Sie werden aus `Shared/` erzeugt: nach Änderungen dort `./tools/playgrounds.sh` ausführen und mitcommitten – nicht in
`playgrounds/` direkt ändern. Unterschiede zur Xcode-Fassung: SwiftUI-Einstieg, Einstellungen im Code (`App.swift`),
**keine Prüfungssperre** (Sonderberechtigung nur mit Xcode) und kein eigenes Link-Schema (`probe://`).

**Tests:** `Tests/` läuft auf GitHub auf einem simulierten iPad (Actions › Testen): Sperre im Browserfenster, Brücke, Fokus-Meldung.

## Testinstanz (coach.pandapy.de)

- Xcode und TestFlight: in Safari `pathfinder://testinstanz` bzw. `probe://testinstanz` öffnen, zurück mit `pathfinder://live`. In der App aus dem Store wirkungslos.
- Swift Playgrounds: in `App.swift` `testinstanz = true` setzen.

## Zweiter Bildschirm und iPadOS 27

Mit Xcode 27 gebaute Apps bekommen den zweiten Bildschirm ab iPadOS 27 nur nach Anmeldung (`registerSceneAccessory`, in
`WebAppViewController`). Dieser Teil wird nur mit Xcode 27 übersetzt: Actions › Bauen › Run workflow › `xcode-27`.

## Prüfungssperre freischalten

Die Berechtigung `com.apple.developer.automatic-assessment-configuration` vergibt Apple auf Antrag
(developer.apple.com › Account › Kontakt / „Request an entitlement“ für Automatic Assessment Configuration).
Nach der Freigabe: in `Pathfinder/Pathfinder.entitlements` (und ggf. `Probe/Probe.entitlements`) den Block
auskommentieren und in Xcode die Capability „Automatic Assessment Configuration“ hinzufügen. Ohne sie meldet
`exam.start` einen Fehler, die App läuft sonst normal.

## Verteilung

Als **Custom App** über Apple School Manager: in App Store Connect bei der App unter *Preise und Verfügbarkeit*
„Privat für bestimmte Organisationen“ wählen und die Organisations-ID der Schule aus Apple School Manager
eintragen. Danach erscheint die App in Apple School Manager unter *Apps und Bücher* und kann per MDM verteilt werden.

## Nächste Schritte

1. Bauen auf GitHub grün, auf dem eigenen iPad testen (Anmelden, Kopplung per QR, Drucken, Dateien).
2. AAC-Berechtigung beantragen; pathfinder-Prüfungen rufen `exam.start` beim Start und `exam.stop` bei Abgabe.
3. Presi: Leinwand-Ansicht für `screen.show` bauen, iPad zeigt Steuerung und Vorschau.
4. Geräteschlüssel und Kopplungen zusätzlich über `store.*` im Schlüsselbund sichern.
