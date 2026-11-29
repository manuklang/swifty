# Swifty

MP3-Ordner laden, Titel anhören und per Wischgeste in vier Kategorien sortieren
(Tinder-Prinzip). Am Ende wird eine Rekordbox-kompatible XML-Playlist exportiert.

| Geste | Kategorie |
|-------|-----------|
| rechts | Peak |
| links  | Easy |
| oben   | Midfield |
| unten  | Thrash |

Am Mac zusätzlich: Pfeiltasten, Leertaste = Play/Pause, ⌘Z = Rückgängig.

## Bauen (benötigt Xcode 15+)
```
brew install xcodegen
xcodegen generate      # erzeugt Swifty.xcodeproj (iOS, iPadOS, macOS)
open Swifty.xcodeproj
```
Logik-Tests: `swift test` (Paket `SwiftyCore`).

## Aufbau
- `Sources/SwiftyCore` – Kategorien, Zuordnung/Undo, Ordner-Scan, XML-Export
- `App/` – SwiftUI-Oberfläche (eine Codebasis für macOS, iOS, iPadOS)
