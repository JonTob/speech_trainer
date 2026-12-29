# Architektur

Das Repository enthält eine Flutter-App (`mobile/`) und eine kleine FastAPI-Anwendung (`api/`). Die App funktioniert ohne die API.

## App

Jede Seite hat ein ViewModel oder arbeitet direkt mit einem Repository. Abhängigkeiten werden über den Konstruktor übergeben, damit Tests sie ersetzen können.

| Klasse | Aufgabe |
|---|---|
| `HomeViewModel` | Thema, Liste der Clips, Anzahl der Übungen und Tage in Folge |
| `PracticeViewModel` | Ablauf einer Aufnahme als `PracticePhase`, höchstens 60 Sekunden |
| `CameraCaptureService` | Zugriff auf das Kamera-Plugin |
| `RecordingRepository` | Videodateien im privaten App-Ordner |
| `SessionRepository` | Rückblicke in `practice_sessions.json` |
| `TopicRepository` | eingebaute Themen, auf Wunsch von der API |

- Ein Rückblick gehört über den Dateinamen zu seinem Clip.
- Alle Versuche zum selben Thema haben die gleiche `exerciseId` und erscheinen in der Übersicht als ein Eintrag. Jeder hat einen eigenen Clip und Rückblick und lässt sich einzeln löschen.
- `practice_sessions.json` wird erst vollständig in eine zweite Datei geschrieben und dann umbenannt. Lässt sich ein Teil nicht lesen, bleibt eine Kopie als `practice_sessions.json.corrupt` liegen.
- Themen lädt die App nur, wenn beim Bauen `API_BASE_URL` gesetzt ist. Schlägt das fehl, nutzt sie die eingebauten und versucht es beim nächsten Themenwechsel erneut.
- Farben stehen in `lib/app_colors.dart`, das Theme in `lib/app.dart`. Rot steht nur für Aufnehmen, Löschen und Fehler.

## API

Die API hat zwei Endpunkte: `GET /api/v1/topics` und `GET /health`. Sie speichert nichts und kennt keine Nutzer. In Produktion braucht sie eine Liste erlaubter Hosts und zeigt keine Dokumentation an. Betrieb und Absicherung beschreibt [DEPLOY.md](DEPLOY.md).

### Logs und Nachvollziehbarkeit

- Pro Anfrage entsteht eine JSON-Zeile mit Zeit, Methode, Pfad, Status, Dauer, User-Agent und Request-ID. Die IP wird auf das Netz gekürzt (`/24` oder `/48`). Query-Parameter und Fehlertexte fehlen, weil sie persönliche Daten enthalten können.
- Die Request-ID steht auch in der Antwort im Header `X-Request-ID`. Lehnt Uvicorn eine Anfrage selbst ab (Überlast, ungültiges HTTP), gibt es keine.
- Erfolgreiche Health-Checks werden nicht protokolliert.
- Beim Start steht der laufende Commit im Log, sofern `GIT_COMMIT` beim Bauen gesetzt war.
- Docker behält höchstens drei Dateien mit je 10 MB.
