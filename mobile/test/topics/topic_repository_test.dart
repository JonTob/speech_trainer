import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:speech_trainer/features/topics/topic.dart';
import 'package:speech_trainer/features/topics/topic_api_service.dart';
import 'package:speech_trainer/features/topics/topic_repository.dart';

TopicRepository _repository(MockClientHandler handler) => TopicRepository(
  api: TopicApiService(
    client: MockClient(handler),
    baseUrl: 'https://api.example.com',
  ),
);

http.Response _json(Object? body, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  test('random topics are drawn from the bundled set', () {
    final repository = TopicRepository();

    for (var attempt = 0; attempt < 100; attempt++) {
      expect(TopicRepository.bundledTopics, contains(repository.randomTopic()));
    }
    expect(TopicRepository.bundledTopics.length, greaterThanOrEqualTo(10));
  });

  test('sends no request without a configured server', () async {
    var calls = 0;
    final repository = TopicRepository(
      api: TopicApiService(
        client: MockClient((_) async {
          calls++;
          return _json(<Object>[]);
        }),
      ),
    );

    await repository.refresh();

    expect(TopicApiService.defaultBaseUrl, isEmpty);
    expect(calls, 0);
    expect(TopicRepository.bundledTopics, contains(repository.randomTopic()));
  });

  for (final baseUrl in [
    'http://[broken',
    'https://',
    'api.example.com',
    'localhost:8000',
    'ftp://api.example.com',
  ]) {
    test('treats the base URL "$baseUrl" as not configured', () async {
      var calls = 0;
      final repository = TopicRepository(
        api: TopicApiService(
          client: MockClient((_) async {
            calls++;
            return _json(<Object>[]);
          }),
          baseUrl: baseUrl,
        ),
      );

      await repository.refresh();

      expect(calls, 0);
      expect(TopicRepository.bundledTopics, contains(repository.randomTopic()));
    });
  }

  test('uses API topics after a successful refresh', () async {
    late Uri requested;
    final repository = _repository((request) async {
      requested = request.url;
      return _json([
        {'title': 'Übung für Größe', 'category': 'Überzeugen'},
      ]);
    });

    await repository.refresh();
    final topic = repository.randomTopic();

    expect(requested.toString(), 'https://api.example.com/api/v1/topics');
    expect(topic.title, 'Übung für Größe');
    expect(topic.category, 'Überzeugen');
  });

  final failures = <String, MockClientHandler>{
    'network errors': (_) async => throw http.ClientException('offline'),
    'server errors': (_) async => _json({'detail': 'nope'}, status: 500),
    'invalid JSON': (_) async => http.Response('<html>', 200),
    'an unexpected shape': (_) async => _json({'title': 'kein Array'}),
    'incomplete topics':
        (_) async => _json([
          {'title': 'ohne Kategorie'},
        ]),
    'an empty list': (_) async => _json(<Object>[]),
  };
  for (final MapEntry(key: name, value: handler) in failures.entries) {
    test('keeps the bundled topics on $name', () async {
      final repository = _repository(handler);

      await repository.refresh();

      expect(TopicRepository.bundledTopics, contains(repository.randomTopic()));
    });
  }

  test('retries after a failure but loads only once', () async {
    var calls = 0;
    final repository = _repository((_) async {
      calls++;
      if (calls == 1) throw http.ClientException('offline');
      return _json([
        {'title': 'Vom Server', 'category': 'Alltag'},
      ]);
    });

    await repository.refresh();
    await Future.wait([repository.refresh(), repository.refresh()]);
    await repository.refresh();

    expect(calls, 2);
    expect(repository.randomTopic().title, 'Vom Server');
  });

  test('never repeats the current topic while alternatives exist', () {
    final repository = _repository((_) async => _json(<Object>[]));
    var current = repository.randomTopic();

    for (var attempt = 0; attempt < 100; attempt++) {
      final Topic next = repository.randomTopic(current: current);
      expect(next.title, isNot(current.title));
      current = next;
    }
  });
}
