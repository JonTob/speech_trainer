import 'dart:math';

import '../../log.dart';
import 'topic.dart';
import 'topic_api_service.dart';

/// Serves the bundled topics until topics from a configured API are loaded.
class TopicRepository {
  TopicRepository({Random? random, TopicApiService? api})
    : _random = random ?? Random(),
      _api = api ?? TopicApiService();

  final Random _random;
  final TopicApiService _api;
  List<Topic> _topics = bundledTopics;
  bool _loadedFromApi = false;
  Future<void>? _pendingRefresh;

  static const bundledTopics = <Topic>[
    Topic(
      title: 'Eine kleine Entscheidung, die viel verändert hat',
      category: 'Geschichten',
    ),
    Topic(
      title: 'Was bedeutet für dich ein guter erster Eindruck?',
      category: 'Alltag',
    ),
    Topic(
      title: 'Eine Fähigkeit, die jede Person lernen sollte',
      category: 'Meinungen',
    ),
    Topic(
      title: 'Beschreibe einen Ort, an dem du gern zur Ruhe kommst',
      category: 'Geschichten',
    ),
    Topic(title: 'Sollte es eine Vier-Tage-Woche geben?', category: 'Debatte'),
    Topic(
      title: 'Ein Gegenstand, den du niemals weggeben würdest',
      category: 'Geschichten',
    ),
    Topic(
      title: 'Was macht Zusammenarbeit wirklich erfolgreich?',
      category: 'Arbeit',
    ),
    Topic(title: 'Erkläre eine Gewohnheit, die dir guttut', category: 'Alltag'),
    Topic(
      title: 'Welche Erfindung hat unseren Alltag am meisten verändert?',
      category: 'Meinungen',
    ),
    Topic(
      title: 'Wie sieht ein idealer freier Tag für dich aus?',
      category: 'Alltag',
    ),
    Topic(
      title: 'Was hast du durch einen Fehler gelernt?',
      category: 'Geschichten',
    ),
    Topic(
      title: 'Sollten Städte mehr Platz für Menschen statt Autos schaffen?',
      category: 'Debatte',
    ),
    Topic(
      title: 'Erkläre ein Thema, für das du dich begeisterst',
      category: 'Meinungen',
    ),
    Topic(
      title: 'Welche drei Dinge machen einen Ort zu einem Zuhause?',
      category: 'Geschichten',
    ),
    Topic(
      title: 'Was bedeutet Erfolg unabhängig von Geld?',
      category: 'Meinungen',
    ),
    Topic(
      title: 'Überzeuge uns von deinem liebsten Buch oder Film',
      category: 'Überzeugen',
    ),
  ];

  /// Loads the topics once per app start. Failures keep the current topics, so
  /// a later call can try again.
  Future<void> refresh() async {
    if (_loadedFromApi) return;
    await (_pendingRefresh ??= _loadFromApi().whenComplete(
      () => _pendingRefresh = null,
    ));
  }

  Future<void> _loadFromApi() async {
    try {
      final topics = await _api.fetchTopics();
      if (topics.isEmpty) return;
      _topics = topics;
      _loadedFromApi = true;
    } on Exception catch (error, stackTrace) {
      logError('Loading the topics failed', error, stackTrace);
    }
  }

  /// Picks a random topic, avoiding [current] whenever there is an alternative.
  Topic randomTopic({Topic? current}) {
    final others =
        _topics.where((topic) => topic.title != current?.title).toList();
    final candidates = others.isEmpty ? _topics : others;
    return candidates[_random.nextInt(candidates.length)];
  }
}
