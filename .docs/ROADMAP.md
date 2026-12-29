# Roadmap

Was für Sprechraum geplant ist, das Wichtigste zuerst. Feste Termine gibt es nicht.

| | Vorhaben | Nutzen |
|---|---|---|
| 1 | [Mehrsprachigkeit](#1-mehrsprachigkeit) | Auch auf Englisch üben |
| 2 | [Offline- und Online-Modus](#2-offline--und-online-modus) | Selbst entscheiden, ob die App den Server nutzt |
| 3 | [Aufnahmen auswerten](#3-aufnahmen-auswerten) | Fortschritt an Zahlen sehen |

## Als Nächstes

### 1. Mehrsprachigkeit

Die App und ihre Themen gibt es zuerst auf Deutsch und Englisch.

- [ ] Texte aus dem Code in Sprachdateien auslagern
- [ ] Sprache des Geräts übernehmen, in der App umstellbar
- [ ] Themen je Sprache in der App und über die API anbieten

### 2. Offline- und Online-Modus

Ein Schalter in der App bestimmt, woher die Themen kommen. Offline nutzt sie nur die eingebauten und stellt keine Netzwerkanfragen. Online kommen Themen und Zufallsauswahl vom Server.

- [ ] Umschalter, der sich die Auswahl merkt
- [ ] Endpunkt für Zufallsthemen in der API
- [ ] Hinweis, wenn der Server nicht erreichbar ist, mit den eingebauten Themen als Ersatz
- [ ] Datenschutztext anpassen

### 3. Aufnahmen auswerten

Der Rückblick zeigt Füllwörter, Sprechtempo und Pausen. Ausgewertet wird nur auf dem Gerät.

- [ ] Vorab klären: Erkennt eine Spracherkennung auf dem Gerät auch „ähm“, und wie groß und langsam wird die App dadurch?
- [ ] Anzahl und Länge der Pausen messen
- [ ] Füllwörter zählen und Wörter pro Minute berechnen
- [ ] Ergebnisse mehrerer Versuche vergleichen
- [ ] Verlauf über mehrere Übungen zeigen

