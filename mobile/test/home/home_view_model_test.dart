import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/home/home_view_model.dart';
import 'package:speech_trainer/features/recordings/practice_session.dart';
import 'package:speech_trainer/features/topics/topic.dart';
import 'package:speech_trainer/features/topics/topic_repository.dart';

import 'fakes.dart';

class _OfflineTopicRepository extends TopicRepository {
  @override
  Future<void> refresh() async {}
}

void main() {
  late FakeRecordingRepository recordings;
  late FakeSessionRepository sessions;
  late DateTime now;
  late HomeViewModel model;

  setUp(() {
    recordings = FakeRecordingRepository();
    sessions = FakeSessionRepository();
    now = DateTime(2026, 6, 15, 12);
    model = HomeViewModel(
      topics: _OfflineTopicRepository(),
      recordings: recordings,
      sessions: sessions,
      now: () => now,
    );
  });

  tearDown(() => model.dispose());

  Future<void> practiceOn(List<DateTime> times) async {
    sessions.sessions.clear();
    for (final (index, time) in times.indexed) {
      sessions.sessions.add(sessionFor(index, createdAt: time));
    }
    await model.load();
  }

  group('streak', () {
    test('is zero without sessions', () async {
      await model.load();
      expect(model.currentStreak, 0);
    });

    test('counts today and the days before', () async {
      await practiceOn([
        DateTime(2026, 6, 15, 8),
        DateTime(2026, 6, 14, 23, 59),
        DateTime(2026, 6, 13),
      ]);
      expect(model.currentStreak, 3);
    });

    test('still counts when the last practice was yesterday', () async {
      await practiceOn([DateTime(2026, 6, 14), DateTime(2026, 6, 13)]);
      expect(model.currentStreak, 2);
    });

    test('is over when the last practice was two days ago', () async {
      await practiceOn([DateTime(2026, 6, 13), DateTime(2026, 6, 12)]);
      expect(model.currentStreak, 0);
    });

    test('ends at a gap', () async {
      await practiceOn([
        DateTime(2026, 6, 15),
        DateTime(2026, 6, 14),
        DateTime(2026, 6, 12),
      ]);
      expect(model.currentStreak, 2);
    });

    test('counts a day with several sessions once', () async {
      await practiceOn([
        DateTime(2026, 6, 15, 7),
        DateTime(2026, 6, 15, 11),
        DateTime(2026, 6, 14, 9),
      ]);
      expect(model.currentStreak, 2);
      expect(model.practiceCount, 3);
    });

    test('uses the local day of a UTC timestamp', () async {
      await practiceOn([DateTime(2026, 6, 15, 0, 30).toUtc()]);
      expect(model.currentStreak, 1);
    });

    // Covers every clock change of the year, whatever the local time zone is.
    test('has no gap or repetition in a whole year', () async {
      now = DateTime(2026, 12, 31, 12);
      await practiceOn([
        for (var day = 1; day <= 365; day++) DateTime(2026, 1, day),
      ]);
      expect(model.currentStreak, 365);
    });
  });

  group('savePractice', () {
    test('stores a session for the clip and its topic', () async {
      const topic = Topic(title: 'Thema', category: 'Test');

      final session = await model.savePractice(clip(1), topic);

      expect(sessions.sessions, [session]);
      expect(session.recordingName, 'clip-1.mp4');
      expect(session.topicTitle, topic.title);
      expect(session.topicCategory, topic.category);
      expect(session.createdAt, now);
      expect(model.practiceCount, 1);
      expect(model.titleFor([clip(1)]), topic.title);
    });
  });

  group('deleteClips', () {
    late List<String> calls;

    setUp(() async {
      calls = [];
      recordings.videos.addAll([clip(2), clip(1)]);
      recordings.onDelete = () => calls.add('clip');
      sessions.sessions.addAll([sessionFor(2), sessionFor(1)]);
      sessions.onDelete = () => calls.add('review');
      await model.load();
    });

    test('removes the clip first and then its review', () async {
      final result = await model.deleteClips([model.exercises.first.first]);

      expect(result, DeleteResult.deleted);
      expect(calls, ['clip', 'review']);
      expect(recordings.videos.single.path, clip(1).path);
      expect(sessions.sessions.single.id, 'session-1');
      expect(model.exercises.single.single.path, clip(1).path);
      expect(model.practiceCount, 1);
    });

    test('touches nothing else when the clip cannot be deleted', () async {
      recordings.deleteError = const FileSystemException('busy');

      final result = await model.deleteClips([model.exercises.first.first]);

      expect(result, DeleteResult.failed);
      expect(calls, ['clip']);
      expect(model.exercises, hasLength(2));
      expect(sessions.sessions, hasLength(2));
    });

    test('continues with the next clip after a failure', () async {
      recordings.onDelete =
          () =>
              recordings.deleteError =
                  recordings.deleteError == null && calls.isEmpty
                      ? const FileSystemException('busy')
                      : null;
      sessions.onDelete = () => calls.add('review');
      calls.clear();

      final result = await model.deleteClips([clip(2), clip(1)]);

      expect(result, DeleteResult.failed);
      expect(calls, ['review']);
      expect(model.exercises.single.single.path, clip(2).path);
    });

    test('reports a review that could not be deleted', () async {
      sessions.deleteError = const FileSystemException('busy');

      final result = await model.deleteClips([model.exercises.first.first]);

      expect(result, DeleteResult.reviewRemains);
      expect(calls, ['clip', 'review']);
      expect(model.exercises.single.single.path, clip(1).path);
      expect(sessions.sessions, hasLength(2));
    });
  });

  group('load failures', () {
    setUp(() {
      recordings.videos.add(clip(1));
      sessions.sessions.add(sessionFor(1));
    });

    test('of sessions keep the clips', () async {
      sessions.listError = const FileSystemException('secret detail');

      await model.load();

      expect(model.exercises, hasLength(1));
      expect(model.loadError, contains('Rückblicke'));
      expect(model.loadError, isNot(contains('secret detail')));
    });

    test('of clips keep the sessions', () async {
      recordings.listError = const FileSystemException('secret detail');

      await model.load();

      expect(model.practiceCount, 1);
      expect(model.loadError, contains('Aufnahmen'));
      expect(model.loadError, isNot(contains('secret detail')));
    });

    test('are cleared by the next successful load', () async {
      recordings.listError = const FileSystemException('busy');
      sessions.listError = const FileSystemException('busy');
      await model.load();
      expect(model.loadError, isNotNull);

      recordings.listError = null;
      sessions.listError = null;
      await model.load();

      expect(model.loadError, isNull);
      expect(model.exercises, hasLength(1));
      expect(model.practiceCount, 1);
    });
  });

  group('initialize', () {
    setUp(() {
      recordings.videos.add(clip(1));
    });

    test('cleans up once and does not wait for it', () async {
      recordings.onCleanup = () => Completer<void>().future;

      model.initialize();
      await pumpEventQueue();

      expect(recordings.cleanups, 1);
      expect(model.exercises, hasLength(1));
    });

    test('loads the clips although the cleanup fails', () async {
      recordings.onCleanup =
          () async => throw const FileSystemException('secret detail');

      model.initialize();
      await pumpEventQueue();

      expect(recordings.cleanups, 1);
      expect(model.exercises, hasLength(1));
      expect(model.loadError, isNull);
    });
  });

  test('describes clips with and without a review', () async {
    sessions.sessions.add(sessionFor(1));
    await model.load();

    expect(model.titleFor([clip(1)]), 'Thema 1');
    expect(model.subtitleFor([clip(1)]), '01.01.2026, 08:05, Sprechtempo');
    expect(model.titleFor([clip(2)]), 'Clip ohne Rückblick');
    expect(model.subtitleFor([clip(2)]), 'Thema unbekannt');
  });

  test('attempts stay together when one in between is deleted', () async {
    const topic = Topic(title: 'Thema', category: 'Test');
    PracticeSession? previous;
    for (final number in [1, 2, 3]) {
      now = now.add(const Duration(minutes: 1));
      recordings.videos.insert(0, clip(number));
      previous = await model.savePractice(
        clip(number),
        topic,
        previous: previous,
      );
    }
    recordings.videos.add(clip(4));
    sessions.sessions.add(sessionFor(4));

    await model.deleteClips([clip(2)]);

    final attempts = model.attemptsWith((
      recording: clip(3),
      session: previous!,
    ));
    expect(attempts.map((a) => a.recording.path), [clip(1).path, clip(3).path]);
    expect(
      [
        for (final exercise in model.exercises)
          [for (final video in exercise) video.path],
      ],
      [
        [clip(3).path, clip(1).path],
        [clip(4).path],
      ],
    );
    expect(model.subtitleFor(model.exercises.first), endsWith('2 Versuche'));
    expect(model.subtitleFor(model.exercises.last), isNot(contains('Versuch')));
    expect(model.practiceCount, 2);
  });

  test('newTopic picks another topic and notifies', () {
    var notifications = 0;
    model.addListener(() => notifications++);
    final previous = model.topic;

    model.newTopic();

    expect(model.topic.title, isNot(previous.title));
    expect(notifications, 1);
  });

  test('finishing a load after dispose is harmless', () async {
    final closed = HomeViewModel(
      topics: _OfflineTopicRepository(),
      recordings: recordings,
      sessions: sessions,
    );
    final loading = closed.load();
    closed.dispose();
    await loading;
  });
}
