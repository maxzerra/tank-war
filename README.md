# Panzer Ayris

Panzer-Duell für zwei Spieler – zu zweit an einem iPad oder online mit zwei Geräten. Läuft im Browser und als App, lokal auch offline.

## Auf dem iPad als App installieren
1. Die Seite in **Safari** öffnen.
2. Auf **Teilen** (Viereck mit Pfeil) tippen → **„Zum Home-Bildschirm“**.
3. Ab jetzt über das Icon starten. Nach dem ersten Start funktioniert das Spiel auch ohne Internet.

## Online spielen
1. Beide öffnen das Spiel und tippen auf **„Online spielen“**.
2. Einer tippt **„Raum erstellen“** und bekommt einen 4-stelligen Code (spielt Rot).
3. Der andere gibt den Code ein und tippt **„Beitreten“** (spielt Türkis).
4. Rot tippt **„Los geht's!“**.

Beide Geräte brauchen dafür Internet. Die Verbindung läuft direkt zwischen den Geräten (WebRTC über PeerJS).

## Updates
Sobald das iPad Internet hat, lädt die App beim Start die neueste Version. Läuft die App schon,
erscheint unten der Knopf „🔄 Neue Version da“.

## Für Entwickler
Die Spiel-Quelle ist `tools/spiel.html`. `index.html`, `sw.js` und `version.txt` werden daraus erzeugt mit:

    python3 tools/build.py tools/spiel.html

Schriften: Bungee und Rubik (SIL Open Font License), lokal in `fonts/`.
Online: PeerJS 1.5.4 (MIT-Lizenz, `licenses/peerjs-LICENSE.txt`) als `peerjs.min.js`.

Live: https://maxzerra.github.io/Panzer-ayris/
