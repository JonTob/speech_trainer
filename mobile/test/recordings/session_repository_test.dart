import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/recordings/practice_session.dart';
import 'package:speech_trainer/features/recordings/session_repository.dart';

void main() {
  late Directory documents;
  late File file;
  late File damagedCopy;
  late SessionRepository repository;

  setUp(() async {
    documents = await Directory.systemTemp.createTemp('sessions_test');
    file = File('${documents.path}/practice_sessions.json');
    damagedCopy = File('${file.path}.corrupt');
    repository = SessionRepository(documentsDirectory: () async => documents);
  });

  tearDown(() => documents.delete(recursive: true));

  PracticeSession session(int number, {String focus = ''}) => PracticeSession(
    id: 'session-$number',
    recordingName: 'clip-$number.mp4',
    topicTitle: 'Thema $number',
    topicCategory: 'Arbeit',
    createdAt: DateTime.utc(2026, 1, number),
    focus: focus,
  );

  Future<Set<String>> storedIds() async => {
    for (final item in await repository.list()) item.id,
  };

  test('save replaces a session with the same id', () async {
    expect(await repository.list(), isEmpty);

    await repository.save(session(1));
    await repository.save(session(2));
    await repository.save(session(1, focus: 'Beispiele'));

    final stored = await repository.list();
    expect(stored, hasLength(2));
    expect(
      stored.singleWhere((item) => item.id == 'session-1').focus,
      'Beispiele',
    );
    expect(await damagedCopy.exists(), isFalse);
  });

  for (final content in ['[{"id": "session-1"', '{"id": "session-1"}']) {
    test('keeps a copy of the unreadable content $content', () async {
      await file.writeAsString(content);
      expect(await repository.list(), isEmpty);

      await repository.save(session(1));

      expect(await storedIds(), {'session-1'});
      expect(await damagedCopy.readAsString(), content);
    });
  }

  test('a malformed entry does not discard the valid ones', () async {
    final content = jsonEncode([
      session(1),
      {'id': 'incomplete'},
      'not an object',
      session(2),
    ]);
    await file.writeAsString(content);

    await repository.save(session(3));

    expect(await storedIds(), {'session-1', 'session-2', 'session-3'});
    expect(await damagedCopy.readAsString(), content);
  });

  test('concurrent updates are not lost', () async {
    await repository.save(session(1));

    await Future.wait([
      for (var number = 2; number <= 5; number++)
        repository.save(session(number)),
      repository.deleteFor(File('/recordings/clip-1.mp4')),
    ]);

    expect(await storedIds(), {
      'session-2',
      'session-3',
      'session-4',
      'session-5',
    });
  });

  test('a failed update does not block later ones', () async {
    var isAvailable = false;
    repository = SessionRepository(
      documentsDirectory:
          () async =>
              isAvailable
                  ? documents
                  : throw const FileSystemException('unavailable'),
    );
    await expectLater(
      repository.save(session(1)),
      throwsA(isA<FileSystemException>()),
    );

    isAvailable = true;
    await repository.save(session(2));

    expect(await storedIds(), {'session-2'});
  });
}
