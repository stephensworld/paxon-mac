# Paxon für macOS (inoffizielle Portierung)

Dies ist eine inoffizielle Portierung des Packet-Radio-Terminals Paxon von
Ulf Haueisen auf macOS. Sie steht wie das Original unter der MIT-Lizenz
(siehe `LICENSE.md`) und ist kein Produkt des ursprünglichen Autors.

## Bauen

Benötigt werden Free Pascal 3.2.2 und ein Lazarus-Quellbaum mit gebautem
`lazbuild` (Widgetset Cocoa). `LAZARUSDIR` zeigt auf diesen Baum.

    mac/make-app.sh

Das Ergebnis liegt in `mac/build/Paxon.app`.

## Stand

- Hauptfenster, Einstellungen, Stationsdatenbank, Sende-Assistent, Verbinden,
  Gerätestatus und Info öffnen sich und sind für macOS skaliert.
- Klänge (Wave-Dateien und Töne) und Drucken (über den Druckdialog von macOS,
  auch als PDF) funktionieren; die mitgelieferten Klangschemata liegen im Bündel
  unter `Contents/Resources/Sound`.
- Hostmode-TNC über serielle Schnittstelle (`/dev/cu.*`) ist portiert, aber
  noch nicht mit Hardware geprüft.
- Nicht enthalten: FlexNet, TFWin, PGP, Sprach-DLLs, Übernahme alter
  Windows-Einstellungen.
- Einstellungen liegen in `~/.config/Paxon Terminal/reg.xml`.

## Entwicklungshilfen

- `PAXON_DEBUG=1`: Protokoll auf der Standardfehlerausgabe.
- `PAXON_SNAPSHOT=<Präfix>`: speichert sichtbare Fenster als PNG.
- `PAXON_ACTION=<Aktionsname>`: führt nach dem Start eine Aktion des
  Hauptfensters aus (z. B. `ActionSettings`).
- `PAXON_TAB=<n>`, `PAXON_MENU=1`, `PAXON_SOUNDTEST=<Datei>`,
  `PAXON_PRINTPDF=<Datei>`: Reiter wählen, Menü auflisten, Klang- und Drucktest
  (brauchen `PAXON_SNAPSHOT`).
