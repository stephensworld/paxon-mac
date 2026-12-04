# Paxon für macOS (inoffizielle Portierung)

Dies ist eine inoffizielle Portierung des Packet-Radio-Terminals Paxon von
Ulf Haueisen auf macOS. Sie steht wie das Original unter der MIT-Lizenz
(siehe `LICENSE.md`) und ist kein Produkt des ursprünglichen Autors.

## Bauen

Benötigt werden Free Pascal 3.2.2 und ein Lazarus-Quellbaum mit gebautem
`lazbuild` (Widgetset Cocoa). `LAZARUSDIR` zeigt auf diesen Baum.

    mac/make-app.sh

Das Ergebnis liegt in `mac/build/Paxon.app`.

Für App Store Connect wird außerdem Xcode benötigt (`xcode-select` auf Xcode.app):
`build.sh` trägt die SDK-Version des installierten Xcode in `LC_BUILD_VERSION`
ein (Mindestversion 12.0, da nur arm64 gebaut wird; gelinkt wird weiter gegen das SDK, das FPC wählt),
`make-app.sh` ergänzt die Info.plist um die Xcode-Schlüssel (`DTSDKName`,
`DTXcode` usw.), alles zur Bauzeit ermittelt.

## Signieren und Sandbox

`mac/make-app.sh` signiert ohne weitere Angaben ad hoc. Mit Umgebungsvariablen:

- `PAXON_SIGN_IDENTITY="Apple Development: …"` (oder `Developer ID Application: …`,
  `Apple Distribution: …`): Signatur mit diesem Zertifikat und Hardened Runtime.
- `PAXON_SANDBOX=1`: zusätzlich App-Sandbox mit `mac/Paxon.entitlements`
  (serielle Schnittstelle, Netzwerk als Client und Server für AXUDP, vom
  Benutzer gewählte Dateien, Drucken). Die Einstellungen liegen dann im
  Container der App.
- `PAXON_BUNDLE_ID=…`: eigene Bündelkennung (Vorgabe `de.stwo.paxon`).
- `PAXON_VERSION=<x.y>`: Versionsnummer (`CFBundleShortVersionString`, Vorgabe 3.1.3012).
- `PAXON_BUILD=<Zahl>`: Buildnummer (`CFBundleVersion`, Vorgabe die Version).
- `PAXON_PROFILE=<Datei.provisionprofile>` (nur mit `PAXON_SANDBOX=1`): wird als
  `Contents/embedded.provisionprofile` eingebettet; die Entitlements erhalten
  dann zusätzlich Application- und Team-Kennung (`PAXON_TEAM_ID`, sonst aus dem
  Profil) in `mac/build/Paxon-store.entitlements`.

`mac/make-pkg.sh` baut daraus das Paket für Mac App Store/TestFlight
(`mac/build/Paxon.pkg`). Nötig sind `PAXON_SIGN_IDENTITY` („Apple Distribution:
…“), `PAXON_INSTALLER_IDENTITY` (Installer-Zertifikat) und `PAXON_PROFILE`; das
Skript lädt nichts hoch, sondern gibt die passende `xcrun altool`-Zeile aus.

Ohne lokale Distributionszertifikate geht es über Xcodes automatische
Signatur: `mac/make-archive.sh` baut das Bündel mit Sandbox, signiert es mit
einem Entwicklungszertifikat (`PAXON_SIGN_IDENTITY`) und den Kennungen des
Teams (`PAXON_TEAM_ID`) und legt daraus `mac/build/archive/Paxon.xcarchive`
samt `ExportOptions.plist` an. Mit `PAXON_UPLOAD=1` lädt es das Archiv per
`xcodebuild -exportArchive -allowProvisioningUpdates` hoch; Xcode signiert dabei
mit den vom Team verwalteten Zertifikaten neu (nötig ist ein in Xcode
angemeldeter Account des Teams).

In der Sandbox geprüft: Start, Einstellungen, Klänge, Drucken als PDF, AXUDP
(Verbindung und Dateiübertragung bytegenau, Sender bzw. Empfänger in der
Sandbox). Zwei Instanzen in der Sandbox laufen nicht gleichzeitig, weil sie
sich den Container und damit die Instanzsperre teilen. Nicht geprüft:
serielle Schnittstelle (der Simulator ist ein Pseudoterminal, das die Sandbox
nicht einstellen lässt) und die Dateidialoge.

Das Symbol ist `mac/icon/Paxon.svg` (Neuzeichnung), gerendert nach
`mac/icon/Paxon-1024.png` mit `rsvg-convert -w 1024`.

## Stand

- Hauptfenster, Einstellungen, Stationsdatenbank, Sende-Assistent, Verbinden,
  Gerätestatus und Info öffnen sich und sind für macOS skaliert.
- Klänge (Wave-Dateien und Töne) und Drucken (über den Druckdialog von macOS,
  auch als PDF) funktionieren; die mitgelieferten Klangschemata liegen im Bündel
  unter `Contents/Resources/Sound`. Da es kein Installationsprogramm gibt,
  gelten die Standardklänge des Windows-Setups, solange ein Ereignis nie
  eingestellt wurde (u. a. `//RING`).
- Hostmode-TNC über serielle Schnittstelle (`/dev/cu.*`) ist portiert und mit
  dem TNC-Simulator geprüft (Verbindungsauf- und -abbau, Fernsteuerbefehle,
  AutoBin und Didadit in beide Richtungen bytegenau, Textversand), aber noch
  nicht mit Hardware oder gegen andere Programme.
- AXUDP als Gerät (Einstellungen → Geräte → Hinzufügen → AXUDP): Adresse und
  Port der Gegenstelle sowie der eigene Port. Das AX.25-Protokoll (Schicht 2,
  Modulo 8) läuft dabei im Programm (`src/Ax25TncU.pas`) und hängt als
  „TNC in Software“ hinter der Hostmode-Logik. Im Feld Initialisierung gehen
  u. a. `O <MaxFrame>`, `F <Frack in s>`, `N <Wiederholungen>`. Automatisch
  geprüft zwischen zwei Paxon-Instanzen über ein Relais, auch mit 15 %
  Paketverlust; im praktischen Einsatz gegen einen AXUDP-Knoten verbunden, dort
  aber nicht systematisch getestet. Die Firewall muss UDP auf dem eigenen Port
  durchlassen.
- Nicht enthalten: FlexNet, TFWin, PGP, Sprach-DLLs, Übernahme alter
  Windows-Einstellungen.
- Einstellungen liegen in `~/.config/Paxon Terminal/reg.xml`.
- Bekannte Fehler: Die Einstellungsdatei kann von zwei Threads gleichzeitig
  geschrieben werden; selten erscheint dann die Fehlermeldung „Unable to create
  file … reg.xml“.

## Entwicklungshilfen

- `PAXON_DEBUG=1`: Protokoll auf der Standardfehlerausgabe.
- `PAXON_SNAPSHOT=<Präfix>`: speichert sichtbare Fenster als PNG.
- `PAXON_ACTION=<Aktionsname>`: führt nach dem Start eine Aktion des
  Hauptfensters aus (z. B. `ActionSettings`).
- `PAXON_TAB=<n>`, `PAXON_MENU=1`, `PAXON_SOUNDTEST=<Datei>`,
  `PAXON_PRINTPDF=<Datei>`: Reiter wählen, Menü auflisten, Klang- und Drucktest
  (brauchen `PAXON_SNAPSHOT`).
- `mac/tools/tncsim.py <Link> [<Protokollordner>]`: TNC-Simulator (WA8DED-
  Hostmode auf einem Pseudoterminal). Ein Connect wird auf einen anderen Kanal
  desselben TNC zurückgeführt, Paxon spricht also mit sich selbst. `<Link>` als
  Port des Geräts eintragen.
- `PAXON_LINKTEST=<Ordner>`: verbindet über das erste Gerät, sendet jede Datei
  aus `<Ordner>/send` mit AutoBin, Didadit und als Text, trennt und beendet das
  Programm; Verlauf in `<Ordner>/linktest.log`, Empfangenes in
  `<Ordner>/received`.
- `PAXON_LINKTEST_CALL=<Rufzeichen>` (und `PAXON_LINKTEST_MYCALL`): der
  Verbindungstest ruft eine andere Station statt der Schleife des Simulators.
- `PAXON_ACTION=DeviceDialog`: öffnet die Eigenschaften des ersten Geräts.
