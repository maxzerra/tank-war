# Panzer Ayris

Panzer-Duell für zwei Spieler an einem iPad. Läuft im Browser und als App, auch offline.

## Auf dem iPad als App installieren
1. Die Seite in **Safari** öffnen.
2. Auf **Teilen** (Viereck mit Pfeil) tippen → **„Zum Home-Bildschirm“**.
3. Ab jetzt über das Icon starten. Nach dem ersten Start funktioniert das Spiel auch ohne Internet.

## Updates
Sobald das iPad Internet hat, lädt die App beim Start die neueste Version. Läuft die App schon,
erscheint unten der Knopf „🔄 Neue Version da“.

## Für Entwickler
Die Spiel-Quelle ist `tools/spiel.html`. `index.html`, `sw.js` und `version.txt` werden daraus erzeugt mit:

    python3 tools/build.py tools/spiel.html

Schriften: Bungee und Rubik (SIL Open Font License), lokal in `fonts/`.

Live: https://maxzerra.github.io/Panzer-ayris/
