# API auf einem eigenen Server betreiben

Die App braucht keinen Server: Ohne API nutzt sie ihre eingebauten Themen. Diese Anleitung ist für alle, die die Themen selbst ausliefern wollen. Sie nutzt Docker Compose für die API und [Caddy](https://caddyserver.com/) für HTTPS auf Debian oder Ubuntu.

Betreibst du eine **veränderte** API öffentlich, musst du ihren Nutzern nach der [AGPL-3.0](../LICENSE) deren Quellcode anbieten, zum Beispiel über ein öffentliches Repository.

## Voraussetzungen

- Ein aktueller Debian- oder Ubuntu-Server mit Root-Zugang
- Eine Domain wie `api.example.com`, deren DNS-Eintrag auf den Server zeigt
- [Docker Engine mit Compose-Plugin](https://docs.docker.com/engine/install/), [Caddy](https://caddyserver.com/docs/install) und Git
- Offene Ports 80 und 443, dazu der SSH-Port

Ersetze `api.example.com` in allen Schritten durch deine Domain.

## 1. API starten

```bash
git clone <REPOSITORY_URL> /opt/speech-trainer
cd /opt/speech-trainer
cp deploy/api.env.example deploy/api.env
nano deploy/api.env   # ALLOWED_HOSTS auf deine Domain setzen
docker build -f api/Dockerfile --build-arg GIT_COMMIT="$(git rev-parse HEAD)" -t speech-trainer-api:local .
docker compose up -d
curl --fail http://127.0.0.1:8000/health
```

Die API ist jetzt nur auf dem Server selbst erreichbar. In Produktion startet sie nicht ohne `ALLOWED_HOSTS` und auch nicht mit Platzhaltern wie `*`.

## 2. HTTPS mit Caddy

Übernimm den Block aus [Caddyfile.example](../deploy/Caddyfile.example) in `/etc/caddy/Caddyfile`. Andere Seiten in der Datei bleiben unverändert.

```bash
sudo -u caddy env HOME=/var/lib/caddy caddy validate --config /etc/caddy/Caddyfile --adapter caddyfile
systemctl reload caddy
curl --fail https://api.example.com/health
curl --fail https://api.example.com/api/v1/topics
```

Das Zertifikat holt und erneuert Caddy selbst. Prüfe immer die öffentliche Adresse: Bei falschem `ALLOWED_HOSTS` ist die API lokal gesund, lehnt Anfragen von außen aber mit `400` ab.

## 3. App bauen

```bash
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com
```

## Aktualisieren und zurückrollen

```bash
cd /opt/speech-trainer
docker tag speech-trainer-api:local speech-trainer-api:previous
git pull
docker build -f api/Dockerfile --build-arg GIT_COMMIT="$(git rev-parse HEAD)" -t speech-trainer-api:local .
docker compose up -d
curl --fail https://api.example.com/health
```

Klappt etwas nicht, startet das die vorige Version wieder:

```bash
docker tag speech-trainer-api:previous speech-trainer-api:local
docker compose up -d --no-build
```

## Logs

```bash
docker compose logs -f api
```

Was darin steht, beschreibt die [Architektur](ARCHITECTURE.md#logs-und-nachvollziehbarkeit). Caddy schreibt ohne eine `log`-Direktive kein Zugriffsprotokoll. Schaltest du eines ein, enthält es vollständige IP-Adressen; lege dann eine Löschfrist fest und passe den [Datenschutztext](../PRIVACY.md) an.

## Server absichern

- Automatische Sicherheitsupdates einschalten (`unattended-upgrades`).
- SSH-Schlüssel statt Passwörtern verwenden. Bleibt der Passwort-Login an, mindestens `fail2ban` einrichten und ein langes, nur dort genutztes Passwort setzen.
- In der Firewall nur benötigte Ports freigeben.
- Die Erreichbarkeit von `https://api.example.com/health` überwachen.

Die API hat kein eigenes Anfragelimit. Der Container ist in [compose.yaml](../compose.yaml) bei CPU, Arbeitsspeicher und Prozessen begrenzt, Uvicorn nimmt je Prozess höchstens 200 gleichzeitige Verbindungen an. Für die heutigen festen Themen reicht das. Vor teureren oder persönlichen Endpunkten braucht es ein Limit und eine Anmeldung.
