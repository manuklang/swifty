# Änderungen

## Unveröffentlicht

- Neue App für iPhone und iPad (SwiftUI): Swifty-Ordner in der Dateien-App, beliebige Ordner wählen, einzelne MP3s
  hinzufügen, Sortierstand je Ordner, Export mit Pfad-Umschreibung für den Computer.
- Rekordbox-XML enthält jetzt BPM und Tonart, dazu M3U8-Export je Kategorie in der nativen App.
- CI baut die native App für Simulator, Gerät (unsignierte IPA) und Mac und testet sie im Simulator.

## 1.1.0

- Neues Aussehen im Stil von DJBOX und Auto-Tagger: Indigo-Oberfläche mit Magenta, Schrift Rubik, runde Knöpfe,
  helle Titelliste und eine Karte mit Farbverlauf. Die vier Kategorien haben feste Farben.
- Ordner lassen sich ins Fenster ziehen. Swifty merkt sich die Sortierung je Ordner und macht beim nächsten Öffnen dort
  weiter. Der zuletzt geöffnete Ordner wird auf dem Startbildschirm angeboten.
- Titel erscheinen sofort. Titel, Interpret, BPM, Tonart und Länge werden danach im Hintergrund aus den Tags geladen.
- Filter (Alle, Offen und je Kategorie) und eine Suche über Titel und Interpret.
- Sortierte Titel lassen sich neu zuordnen oder in der Liste wieder freigeben.
- Überspringen (`S`), Sprung auf 25, 50 und 75 % (`J`), Lautstärke, Zeitanzeige und Vorhören ab 35 %.
- Export als Rekordbox-XML (jetzt mit BPM und Tonart) oder als M3U8-Datei je Kategorie.
- „Sortierung zurücksetzen“ im Menü Ablage. Rückgängig geht über die Taste oder das Menü Bearbeiten.
- macOS: Titelleiste im Fenster, DMG für Intel und Apple-Chip, App mit Ad-hoc-Signatur.
- Neues App-Symbol: der Origami-Vogel der Familie, in Violett und Blau mit den vier Kategoriefarben am Rand. Zwei Varianten: mit Rand für macOS, randlos für Windows und Linux. Dazu Webseite und Dokumentation.

## 1.0.1

- macOS: App wird ad hoc signiert, damit sie nicht als „beschädigt“ gemeldet wird. DMG für Intel und Apple-Chip.

## 1.0.0

- Erste Version: MP3-Ordner lesen, abspielen, per Wischen oder Pfeiltasten sortieren, als Rekordbox-XML exportieren.
