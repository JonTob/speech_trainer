import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/recordings/practice_session.dart';

void main() {
  final session = PracticeSession(
    id: 'session-1',
    recordingName: 'clip.mp4',
    topicTitle: 'Was bedeutet Zusammenarbeit?',
    topicCategory: 'Arbeit',
    createdAt: DateTime.utc(2026, 10, 4, 12, 30),
    focus: 'Klare Struktur',
    wentWell: 'Ich habe ein Beispiel verwendet.',
    nextTime: 'Eine längere Pause vor dem Fazit.',
  );

  test('practice reflection survives JSON serialization', () {
    final json = jsonDecode(jsonEncode(session.toJson()));
    final decoded = PracticeSession.fromJson(json as Map<String, dynamic>);

    expect(json, isNot(contains('recordingPath')));
    expect(decoded.id, session.id);
    expect(decoded.recordingName, session.recordingName);
    expect(decoded.topicTitle, session.topicTitle);
    expect(decoded.topicCategory, session.topicCategory);
    expect(decoded.createdAt, session.createdAt);
    expect(decoded.focus, session.focus);
    expect(decoded.wentWell, session.wentWell);
    expect(decoded.nextTime, session.nextTime);
  });

  test('the full path of the first version is read as a file name', () {
    final json = {...session.toJson(), 'recordingPath': '/data/clip.mp4'}
      ..remove('recordingName');

    expect(PracticeSession.fromJson(json).recordingName, 'clip.mp4');
  });

  test('goal and exercise survive review and storage', () {
    final json = {
      ...session.toJson(),
      'goal': 'Mehr Pausen',
      'exerciseId': 'first',
    };
    final reviewed = PracticeSession.fromJson(
      json,
    ).withReview(focus: '', wentWell: '', nextTime: '');
    final stored = PracticeSession.fromJson(reviewed.toJson());

    expect(stored.goal, 'Mehr Pausen');
    expect(stored.exerciseId, 'first');
  });

  test('sessions stored before there were attempts are their own exercise', () {
    final json =
        session.toJson()
          ..remove('goal')
          ..remove('exerciseId');
    final decoded = PracticeSession.fromJson(json);

    expect(decoded.goal, isNull);
    expect(decoded.exerciseId, session.id);
  });

  test('the next goal is the note for next time, otherwise the focus', () {
    PracticeSession review(String focus, String nextTime) =>
        session.withReview(focus: focus, wentWell: '', nextTime: nextTime);

    expect(review('Sprechtempo', 'Mehr Pausen').nextGoal, 'Mehr Pausen');
    expect(review('Sprechtempo', '').nextGoal, 'Sprechtempo');
    expect(review('', '').nextGoal, isNull);
  });

  test('isFor matches the file name regardless of the directory', () {
    expect(session.isFor(File('/new/container/clip.mp4')), isTrue);
    expect(session.isFor(File('/new/container/other-clip.mp4')), isFalse);
  });
}
