# Sprechraum

Sprechraum hilft dir, freies Sprechen zu üben: Die App gibt dir ein zufälliges Thema, nimmt dich bis zu eine Minute lang auf und fragt danach, was gut lief und was du beim nächsten Mal probierst. Alles bleibt auf deinem Gerät.

- Zufällige Themen zum Beispiel aus Alltag, Meinungen, Debatte und Geschichten
- Aufnahme mit Kamera und Mikrofon, höchstens 60 Sekunden
- Ansehen, einen Fokus wählen und einen kurzen Rückblick schreiben
- Das gleiche Thema mit einem Vorsatz beliebig oft neu aufnehmen und alle Versuche vergleichen
- Anzahl der Übungen und Tage in Folge
- Kein Konto, keine Werbung, kein Tracking

Getestet ist die App bisher auf Android. Das Projekt für iOS ist enthalten, aber noch nicht auf einem Gerät erprobt.

## App starten

Du brauchst [Flutter](https://docs.flutter.dev/get-started/install) 3.29.3 und ein Android-Gerät oder einen Emulator.

```bash
cd mobile
flutter pub get
flutter run
```

Mehr ist nicht nötig: Die App bringt ihre Themen mit und stellt ohne Serveradresse keine Netzwerkanfragen.

Der Release-Build ist mit dem Debug-Schlüssel signiert. Das reicht zum Ausprobieren. Zum Veröffentlichen brauchst du eine [eigene Signatur](https://docs.flutter.dev/deployment/android#sign-the-app).

## Themen von einer API laden (optional)

Die kleine FastAPI-Anwendung in `api/` liefert die Themenliste. Mit [uv](https://docs.astral.sh/uv/) startest du sie lokal:

```bash
cd api
uv sync --dev
uv run uvicorn app.main:app --reload
```

Die API läuft dann unter `http://127.0.0.1:8000`, ihre Dokumentation unter `/docs`. Verbinde die App auf einem Android-Gerät damit:

```bash
adb reverse tcp:8000 tcp:8000
flutter run --dart-define=API_BASE_URL=http://localhost:8000
```

Von der Adresse zählt nur der Ursprung aus Schema, Host und Port. Ist die API nicht erreichbar, nutzt die App ihre eingebauten Themen. Wie du die API auf einem eigenen Server mit HTTPS betreibst, zeigt die [Deployment-Anleitung](.docs/DEPLOY.md).

## Aufbau

| Ordner | Inhalt |
|---|---|
| `mobile/` | Flutter-App |
| `api/` | FastAPI-Anwendung für die Themen |
| `deploy/` | Vorlagen für den Serverbetrieb |
| `.docs/` | [Architektur](.docs/ARCHITECTURE.md), [Roadmap](.docs/ROADMAP.md) |

## Datenschutz

Die App lädt keine Aufnahmen oder Rückblicke hoch. Unter Android sind sie auch von Cloud-Backups ausgeschlossen, unter iOS noch nicht. Beim Deinstallieren gehen sie verloren. Einzelheiten stehen im [Datenschutztext](PRIVACY.md).

## Mitmachen

Hinweise für Beiträge stehen in [CONTRIBUTING.md](CONTRIBUTING.md). Sicherheitslücken melde bitte nicht öffentlich, sondern wie in [SECURITY.md](SECURITY.md) beschrieben.

## Lizenz

Copyright (C) 2026 JonTob

Sprechraum steht unter der [GNU Affero General Public License, Version 3](LICENSE) (`AGPL-3.0-only`). Du darfst den Code nutzen, verändern und weitergeben. Gibst du eine veränderte Fassung weiter oder bietest du sie anderen über das Netz an, musst du deren Quellcode unter derselben Lizenz zugänglich machen. Maßgeblich ist der Lizenztext.
