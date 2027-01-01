<p align="center"><img src="electron/build/icon.png" width="128" alt="Swifty-Symbol: weißer Origami-Vogel auf einer Schallplatte, umgeben von vier farbigen Richtungsmarken"></p>

# Swifty

Swifty sortiert MP3s per Wischen. Du öffnest einen Ordner, hörst jeden Titel an und schiebst ihn in einen von vier
Stapeln: nach rechts **Peak**, nach links **Easy**, nach oben **Midfield**, nach unten **Thrash**. Am Ende exportierst du
Playlists, die deine DJ-Software öffnet. Deine Dateien werden dabei nie verändert.

[Webseite](https://manuklang.github.io/swifty/) | [Download](https://github.com/manuklang/swifty/releases/latest) | [Änderungen](CHANGELOG.md)

![Swifty mit Titelliste, Karte und den vier Kategorien](site/assets/screens/swifty-sortiert.webp)

## Installieren

1. Von den [Releases](https://github.com/manuklang/swifty/releases/latest) laden:
   - **Mac:** `Swifty-<Version>-arm64.dmg` für Apple-Chips, `Swifty-<Version>.dmg` für Intel. Swifty in den
     Programme-Ordner ziehen.
   - **Windows:** `Swifty.Setup.<Version>.exe` (Installer) oder `Swifty.<Version>.exe` (portabel).
   - **Linux:** `Swifty-<Version>.AppImage` oder `swifty_<Version>_amd64.deb`.
2. Die Mac-App ist nicht von Apple notarisiert. Einmal im Terminal freigeben:

   ```bash
   xattr -cr /Applications/Swifty.app
   ```

   Alternativ: Rechtsklick auf die App, „Öffnen“, bestätigen.

## Bedienen

1. **Ordner öffnen** oder einen Ordner ins Fenster ziehen. Unterordner werden mitgelesen.
2. Der Titel startet ab 35 % (abschaltbar). Dann wischen oder eine Taste drücken.

| Taste | Wirkung |
| --- | --- |
| `→` `←` `↑` `↓` | Peak, Easy, Midfield, Thrash |
| `Leertaste` | Abspielen und Pause |
| `S` | Titel überspringen |
| `J` | Sprung auf 25, 50, 75 % |
| `⌘Z` / `Strg+Z` | Letzte Zuordnung zurücknehmen |
| `⌘O` | Ordner öffnen |
| `⌘E` / `⇧⌘E` | Export als XML / M3U8 |

## Funktionen

- Die Sortierung wird je Ordner gespeichert und beim nächsten Öffnen fortgesetzt.
- Titel, Interpret, BPM, Tonart und Länge kommen aus den ID3-Tags und laden im Hintergrund nach.
- Filter nach Offen oder Kategorie, Suche über Titel und Interpret, Neuzuordnung per Klick.
- Export als **Rekordbox-XML** (eine Datei, vier Playlists, mit BPM und Tonart) oder als **M3U8** je Kategorie.
  rekordbox, Mixxx, VirtualDJ, DJBOX und andere lesen das ein.

## Selbst bauen

```bash
cd electron
npm install
npm start          # App starten
npm test           # Tests
npm run dist:mac   # oder dist:win, dist:linux
```

Der Workflow [`electron.yml`](.github/workflows/electron.yml) baut für alle drei Systeme. Mit „Run workflow“,
`release` an und einem Tag erscheint ein neues Release.

## iPhone und iPad

Im Ordner `App/` liegt die native SwiftUI-App für iPhone, iPad und Mac, erzeugt mit XcodeGen (`project.yml`) auf Basis
des Swift-Pakets `SwiftyCore`. Sie bietet dieselben Funktionen wie die Desktop-Version (Wischen, Filter, Suche,
Vorhören, Sortierstand je Ordner, Export) und vier Wege, MP3s hineinzubekommen:

1. **Swifty-Ordner in der Dateien-App:** Unter „Auf meinem iPhone“ (oder „iPad“) erscheint der Ordner „Swifty“. Dort
   legst du MP3s per Dateien-App, AirDrop oder Kabel vom Computer ab.
2. **Ordner wählen:** Jeder Ordner der Dateien-App geht, auch aus iCloud Drive, von USB-Sticks oder aus dem Netzwerk.
   Swifty merkt sich den zuletzt geöffneten Ordner.
3. **MP3-Dateien hinzufügen:** einzelne Dateien auswählen, Swifty kopiert sie in den Swifty-Ordner.
4. **Ordner ins Fenster ziehen** (iPad mit Split View und Mac).

Die MP3s liegen auf dem Gerät, die DJ-Software aber auf dem Computer. Beim Export gibst du deshalb den Ordnerpfad am
Computer an (zum Beispiel `/Users/du/Music/Techno`). Swifty schreibt dann diese Pfade in die XML und die M3U8-Dateien.

Der Workflow [`build.yml`](.github/workflows/build.yml) führt die Logik-Tests aus, baut die App für iPhone-Simulator,
Gerät und Mac und legt eine **unsignierte IPA** als Artifact ab. Der Workflow
[`ios-screens.yml`](.github/workflows/ios-screens.yml) startet die App im Simulator auf iPhone und iPad.

**Stand:** Die App kompiliert, die Logik-Tests laufen, und sie startet im Simulator auf iPhone und iPad. Auf einem
echten Gerät ist sie noch nicht getestet. Die IPA ist nicht signiert. Zum Installieren brauchst du entweder Xcode mit
deiner Apple-ID (`xcodegen generate`, dann auf dem Gerät starten) oder ein Sideloading-Werkzeug. Für TestFlight und den
App Store ist ein Apple-Developer-Konto nötig.

## Lizenz

MIT, siehe [LICENSE](LICENSE). Die Schrift Rubik steht unter der SIL Open Font License.
