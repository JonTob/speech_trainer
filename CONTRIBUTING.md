# Mitmachen

Schön, dass du helfen willst. Für kleine Korrekturen genügt ein Pull Request. Besprich größere Änderungen bitte vorher in einem Issue. Offene Aufgaben stehen in der [Roadmap](.docs/ROADMAP.md).

## Einrichten

Wie du App und API startest, steht im [README](README.md). Die CI nutzt Flutter 3.29.3 und Python 3.11 mit [uv](https://docs.astral.sh/uv/).

## Vor dem Pull Request

Dieselben Prüfungen laufen auch auf GitHub.

App:

```bash
cd mobile
dart format lib test
flutter analyze
flutter test
```

API:

```bash
cd api
uv sync --dev
uv run ruff check app tests
uv run pytest
```

## Leitlinien

- Halte Änderungen klein und auf ein Thema beschränkt.
- Ergänze Tests für neues Verhalten und behobene Fehler.
- Bezeichner, Kommentare und Commit-Nachrichten sind auf Englisch, Texte in der App und die Doku auf Deutsch.
- Aufnahmen und Rückblicke verlassen das Gerät nicht. Änderungen daran brauchen vorher eine Diskussion und einen angepassten [Datenschutztext](PRIVACY.md).
- Keine Zugangsdaten, privaten Adressen oder echten Aufnahmen einchecken.

Sicherheitslücken meldest du bitte wie in [SECURITY.md](SECURITY.md) beschrieben.

Mit deinem Beitrag stimmst du zu, dass er unter der [AGPL-3.0](LICENSE) steht.
