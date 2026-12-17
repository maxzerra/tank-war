# Tank War

Panzer-Spiel – zu zweit an einem iPad oder online mit 2 bis 4 Geräten (jeder gegen jeden). Läuft im Browser und als App, lokal auch offline.

## Auf dem iPad als App installieren
1. Die Seite in **Safari** öffnen.
2. Auf **Teilen** (Viereck mit Pfeil) tippen → **„Zum Home-Bildschirm“**.
3. Ab jetzt über das Icon starten. Nach dem ersten Start funktioniert das Spiel auch ohne Internet.

## Online spielen
1. Alle tippen auf **„Online spielen“**.
2. Einer tippt **„Raum erstellen“**, gibt dem Raum einen Namen und wählt **Öffentlich** oder **Privat (mit Passwort)**. Er spielt Rot.
3. Der Raum erscheint bei allen anderen automatisch unter **„Offene Räume“**. Antippen → (bei Privat Passwort eingeben) → beitreten. Wer beitritt, spielt Türkis, Gelb oder Lila – bis zu 4 Spieler.
4. Rot tippt **„Los geht's!“**, sobald alle da sind. Bei 3 Spielern ist das Feld 10×7 statt 9×6 Felder, bei 4 Spielern 12×8.

Alle Geräte brauchen Internet – sie müssen nicht im selben WLAN sein. Das Spiel läuft direkt zwischen den Geräten (WebRTC über PeerJS).
Klappt die Direktverbindung nicht (z. B. verschiedene Netze, Schul-WLAN, PeerJS-Server nicht erreichbar), nimmt das Spiel nach ein paar Sekunden automatisch die Umleitung über die MQTT-Server.
Die Raumliste läuft über öffentliche MQTT-Server (HiveMQ, EMQX, Eclipse) – Raumnamen sind für alle sichtbar, Passwörter nicht.

## Updates
Sobald das iPad Internet hat, lädt die App beim Start die neueste Version. Läuft die App schon,
erscheint oben der Knopf „🔄 Neue Version da“. Unten rechts im Menü steht die Version (antippen = prüfen).

## Für Entwickler
Die Spiel-Quelle ist `tools/spiel.html`. `index.html`, `sw.js` und `version.txt` werden daraus erzeugt mit:

    python3 tools/build.py tools/spiel.html

Schriften: Bungee und Rubik (SIL Open Font License), lokal in `fonts/`.
Online: PeerJS 1.5.4 (MIT-Lizenz, `licenses/peerjs-LICENSE.txt`) als `peerjs.min.js`.

Live: https://maxzerra.github.io/tank-war/
