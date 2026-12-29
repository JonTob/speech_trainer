# Datenschutz

Stand: Dezember 2026

Kurz gesagt: Deine Aufnahmen und Rückblicke bleiben auf deinem Gerät. Die App hat kein Konto, keine Werbung und keine Analyse- oder Tracking-Dienste.

Der Text beschreibt den Code in diesem Repository. Wer die App verändert, selbst verteilt oder einen Server betreibt, ist für die eigene Fassung verantwortlich und muss diesen Text bei Bedarf ergänzen, etwa um Name und Kontakt.

## Auf dem Gerät

| Daten | Zweck | Löschen |
|---|---|---|
| Videos mit Ton | Ansehen deiner Übungen | in der App je Clip |
| Rückblicke: Thema, Zeitpunkt, Fokus, deine Notizen, dein Vorsatz, Zuordnung mehrerer Versuche | Rückblick, Vergleich der Versuche, Anzahl der Übungen, Serie | zusammen mit dem Clip |

- **Speicherort:** im privaten Bereich der App, nicht in der Galerie.
- **Kamera und Mikrofon:** werden nur auf der Aufnahmeseite benutzt. Gespeichert wird erst ab „Aufnahme starten“. Verlässt du die App währenddessen, wird die Aufnahme beendet und gespeichert.
- **Verworfene oder nicht gespeicherte Aufnahmen:** werden gelöscht. Bleibt nach einem Absturz ein Rest zurück, entfernt ihn die App unter Android bei einem späteren Start.
- **Beschädigte Rückblicke:** Ist die Datei mit den Rückblicken beschädigt, behält die App eine Kopie auf dem Gerät. Diese verschwindet erst mit den App-Daten.
- **Alles löschen:** App deinstallieren oder ihre Daten in den Android-Einstellungen löschen.

### Backups

- **Android:** Die App schließt ihre Daten vom Cloud-Backup und von der Übertragung auf ein neues Gerät aus.
- **iOS:** Dieser Ausschluss fehlt noch. Aufnahmen und Rückblicke können in iCloud- oder Computer-Backups landen.

## Verbindung zu einem Server

Ohne Serveradresse beim Bauen (`API_BASE_URL`) stellt die App keine Netzwerkanfragen.

Mit Serveradresse lädt sie einmal pro Start die Themenliste. Klappt das nicht, versucht sie es beim nächsten Themenwechsel erneut. Dabei überträgt sie keine Aufnahmen, Rückblicke oder Kennungen. Technisch bedingt sieht der Server die IP-Adresse und eine allgemeine Programmkennung.

Die API aus diesem Repository protokolliert je Anfrage Zeitpunkt, Methode, Pfad, Status, Dauer, eine zufällige Anfragenummer, die Programmkennung und die **gekürzte** IP-Adresse (IPv4 auf `/24`, IPv6 auf `/48`). Das dient der Fehlersuche und dem Schutz vor Missbrauch. Die Protokolle sind auf etwa 30 MB begrenzt, danach werden die ältesten Einträge überschrieben. Eine feste Frist in Tagen gibt es nicht.

Der vorgeschaltete Webserver kann eigene Protokolle führen. In der [Anleitung](.docs/DEPLOY.md) ist sein Zugriffsprotokoll ausgeschaltet.
