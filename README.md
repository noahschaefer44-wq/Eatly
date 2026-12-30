# Eatly

Essensplan fürs iPhone: Slimely plant die Woche, passend zu Laden, Budget und Küche. Rezepte lassen sich aus TikTok teilen.

- `App/` Oberfläche (SwiftUI, iOS 26), `Teilen/` Teilen-Menü, `EatlyCore/` Logik mit Tests (`cd EatlyCore && swift test`)
- `inhalt/` Zutaten, Rezepte, Unverträglichkeiten (`enthaelt.txt`), Ersatzprodukte (`ersatz.txt`), Läden und Nährwerte als Textdateien. Nach Änderungen: `python3 inhalt/bauen.py`
- Zweig `aufbau`: baut für den Simulator und macht Bildschirmfotos. Zweig `main`: baut die IPA und veröffentlicht sie unter Releases.

Quellen: Bundeslebensmittelschlüssel 4.0, Max Rubner-Institut (CC BY 4.0), DOI 10.25826/Data20251217-134202-0. Strichcodes von Open Food Facts (ODbL). Fotos von Unsplash und Wikimedia Commons, einzeln aufgeführt in `App/Bilder/quellen.json`. Logos sind Marken ihrer Inhaber. Schrift: siehe `App/Fonts/LIZENZEN.txt`.
