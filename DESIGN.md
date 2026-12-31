# Design

Swifty übernimmt die Gestaltung von DJBOX und Auto-Tagger. Die Werte stehen in `electron/src/styles.css` und
`site/style.css`.

| Rolle | Wert |
| --- | --- |
| Schale | `#272645` |
| Nacht (Verlaufsende, Brunnen) | `#101032` |
| Akzent | `#3c3abe` |
| Magenta (Verlaufsakzent) | `#c22e87` |
| Helle Karte | `#fcfcff`, Text `#2d2e37`, Text 2 `#5d5d72` |
| Peak | `#ff5470` (→) |
| Easy | `#4fe39a` (←) |
| Midfield | `#ffb04a` (↑) |
| Thrash | `#c79bff` (↓) |
| Deck-Farben | `#8fa6ff`, `#ff7dbb` |

- Schrift: Rubik 400, 500, 600 (SIL OFL, Lizenz in `electron/src/fonts/OFL.txt`), tabellarische Ziffern.
- Hintergrund: Schale mit zwei Radialverläufen (Magenta oben links, Akzent unten links).
- Knöpfe sind Kapseln: weiß auf dunkel für die Hauptaktion, `rgb(255 255 255 / .16)` für den Rest.
- Die Titelliste liegt auf einer hellen Karte mit großem Radius, die Karte zum Wischen hat einen Verlauf von Akzent nach
  Nacht mit Magenta-Schimmer.
- Die Screenshots auf der Webseite stammen aus der echten App.
