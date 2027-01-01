# Server betreiben

Ein Image enthält den Spielserver und die Web-Version. Es braucht nur ein Datenverzeichnis.

## Bauen

```bash
server/build_docker.sh            # baut chrbayer/wrs-server:flutter
server/build_docker.sh --push     # lädt es zusätzlich hoch
```

`chrbayer/wrs-server:latest` ist noch der Server des Godot-Spiels (Port 7778). Der neue heißt deshalb `:flutter`; beide können nebeneinander laufen.

## Lokal

```bash
docker run -d --name wrs --restart unless-stopped \
  -v wrs-data:/data -p 8080:8080 chrbayer/wrs-server:flutter
```

- Im Browser: `http://localhost:8080/`
- In der App als Server die Adresse des Rechners im WLAN eintragen, z. B. `192.168.1.10:8080`. Die Firewall muss den Port freigeben.

Ohne Verschlüsselung nur im eigenen Netz verwenden: Tickets wären sonst mitlesbar.

## Im Internet

Hinter einem Webserver, der die Verschlüsselung übernimmt:

```bash
docker run -d --name wrs --restart unless-stopped \
  --read-only --tmpfs /tmp --cap-drop=ALL --security-opt no-new-privileges --pids-limit 256 \
  -v wrs-data:/data -p 127.0.0.1:8080:8080 \
  --memory 1g --cpus 2 \
  -e WRS_BEHIND_PROXY=true -e WRS_MAX_GAMES=1000 \
  -e WRS_OPERATOR='Vorname Nachname; Straße 1; 12345 Ort' \
  -e WRS_EMAIL='info@example.org' -e WRS_LOG_DAYS=14 \
  chrbayer/wrs-server:flutter
```

Beispiel für Apache mit eigener Subdomain (ab 2.4.47, Module `proxy`, `proxy_http`, `ssl`):

```apache
<VirtualHost *:443>
  ServerName wrs.criby.de
  # SSL-Einstellungen wie gewohnt
  ProxyPass        /api/play http://127.0.0.1:8080/api/play upgrade=websocket
  ProxyPass        /         http://127.0.0.1:8080/
  ProxyPassReverse /         http://127.0.0.1:8080/
</VirtualHost>
```

Die Web-Version erwartet, im Wurzelverzeichnis ihrer Adresse zu liegen.

Ohne weitere Angaben darf jeder Partien erstellen. Wer das nicht möchte, setzt mit `-e WRS_PASSWORD='...'` ein Passwort.

Die App schlägt `https://wrs.criby.de/` vor (`OnlineStore.publicServer`), die Web-Version den Server, von dem sie stammt. Beides lässt sich beim Erstellen und Beitreten ändern.

## Einstellungen

| Variable | Vorgabe | Bedeutung |
|---|---|---|
| `WRS_PASSWORD` | leer | Nötig zum Erstellen von Partien. Zum Beitreten reicht der Code. |
| `WRS_MAX_GAMES` | 200 | Höchstzahl wartender und laufender Partien |
| `WRS_BEHIND_PROXY` | false | `true` nur hinter einem eigenen Webserver: Er meldet dann die Adressen der Spieler, die für die Sperre nach Fehlversuchen gebraucht werden. |
| `WRS_TLS_CERT`, `WRS_TLS_KEY` | leer | Eigenes Zertifikat statt eines Webservers davor. Nach einer Erneuerung neu starten. |
| `WRS_OPERATOR`, `WRS_EMAIL` | leer | Name und Anschrift (Zeilen mit `;` getrennt) und E-Mail des Betreibers. Damit gibt es Impressum und Datenschutzerklärung unter `/impressum` und `/datenschutz` und in der App. |
| `WRS_LOG_DAYS` | leer | Nach wie vielen Tagen der Webserver davor sein Protokoll löscht. Steht so in der Datenschutzerklärung. |
| `WRS_LOCAL_PUSH` | false | `true` erlaubt Benachrichtigungen über einen Push-Dienst im eigenen Netz, auch unverschlüsselt. Nur setzen, wenn alle Spieler vertrauenswürdig sind: Sie bestimmen, welche Adresse der Server anspricht. |
| `WRS_PORT` | 8080 | Port im Container |

## Impressum und Datenschutz

Die Texte stehen in `server/lib/src/legal.dart` und beschreiben, was der Server wirklich speichert. Wer daran etwas ändert, muss auch die Texte ändern. Sie ersetzen keine Rechtsberatung. Damit Browser nichts bei Google laden, holt die Web-Version auch Ersatzschriften nur vom eigenen Server (`app/web/flutter_bootstrap.js`); seltene Zeichen in Namen erscheinen dort als Kästchen.

## Daten

- Alles liegt in `/data/wrs.db`. Ein Verzeichnis des Rechners statt eines Volumes muss `10001:10001` gehören.
- Sicherung: Container anhalten und das Verzeichnis kopieren.
- Automatisch gelöscht werden unberührte Partien: wartende nach 7, beendete nach 30, laufende nach 90 Tagen.
- Je Adresse sind höchstens 20 neue Partien pro Stunde, 50 pro Tag und 100 gleichzeitige Verbindungen erlaubt. Bei IPv6 zählt das ganze Netz (/64). Die Adressen stehen nur im Arbeitsspeicher.
- Partien mit einem Platz für alle stehen bis zum Start in einer Liste, die jeder abrufen kann, ohne Namen und Code. Aus ihr kann eine Adresse höchstens 20 Partien pro Stunde beitreten.
- App und Server müssen zusammen aktualisiert werden (`protocolVersion`).
- Nach 10 Fehlversuchen in 10 Minuten (Code, Ticket, Passwort) ist eine Adresse vorübergehend gesperrt.
