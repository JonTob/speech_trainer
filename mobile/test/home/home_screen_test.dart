import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/home/home_screen.dart';
import 'package:speech_trainer/features/home/recordings_screen.dart';
import 'package:speech_trainer/features/practice/practice_screen.dart';
import 'package:speech_trainer/features/recordings/recording_tile.dart';
import 'package:speech_trainer/features/recordings/session_review_screen.dart';
import 'package:speech_trainer/features/topics/topic_repository.dart';

import 'fakes.dart';

void main() {
  late FakeRecordingRepository recordings;
  late FakeSessionRepository sessions;

  setUp(() {
    recordings = FakeRecordingRepository();
    sessions = FakeSessionRepository();
  });

  void addClips(int count) {
    for (var number = count; number >= 1; number--) {
      recordings.videos.add(clip(number));
      sessions.sessions.add(sessionFor(number));
    }
  }

  Future<void> pumpHome(WidgetTester tester) async {
    // Tall enough for the whole page, because its list builds lazily.
    tester.view.physicalSize = const Size(500, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(recordings: recordings, sessions: sessions)),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('five clips are all shown without the entry for more', (
    tester,
  ) async {
    addClips(5);
    await pumpHome(tester);

    expect(find.byType(RecordingTile), findsNWidgets(5));
    expect(find.textContaining('anzeigen'), findsNothing);
  });

  testWidgets('more clips are reachable, and home follows a deletion there', (
    tester,
  ) async {
    addClips(7);
    await pumpHome(tester);
    expect(find.byType(RecordingTile), findsNWidgets(5));
    expect(find.text('Thema 2'), findsNothing);

    await tester.tap(find.text('Alle 7 anzeigen'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordingsScreen), findsOneWidget);
    expect(find.byType(RecordingTile), findsNWidgets(7));

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(RecordingTile, 'Thema 7'),
        matching: find.byTooltip('Löschen'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();
    expect(find.byType(RecordingTile), findsNWidgets(6));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Alle 6 anzeigen'), findsOneWidget);
    expect(find.text('Thema 7'), findsNothing);
    expect(find.text('Thema 2'), findsOneWidget);
  });

  testWidgets('cancelling the deletion keeps the clip', (tester) async {
    addClips(1);
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    expect(find.text('Clip löschen?'), findsOneWidget);
    await tester.tap(find.text('Abbrechen'));
    await tester.pumpAndSettle();

    expect(find.byType(RecordingTile), findsOneWidget);
    expect(recordings.videos, hasLength(1));
    expect(sessions.sessions, hasLength(1));
  });

  testWidgets('confirming the deletion removes clip and review', (
    tester,
  ) async {
    addClips(1);
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(find.byType(RecordingTile), findsNothing);
    expect(recordings.videos, isEmpty);
    expect(sessions.sessions, isEmpty);
  });

  testWidgets('a failed deletion shows no technical details', (tester) async {
    addClips(1);
    recordings.deleteError = const FileSystemException('secret detail');
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(find.textContaining('konnte nicht gelöscht werden'), findsOneWidget);
    expect(find.textContaining('secret detail'), findsNothing);
    expect(find.byType(RecordingTile), findsOneWidget);
  });

  testWidgets('a review that could not be deleted is reported truthfully', (
    tester,
  ) async {
    addClips(1);
    sessions.deleteError = const FileSystemException('secret detail');
    await pumpHome(tester);

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Löschen'));
    await tester.pumpAndSettle();

    expect(
      find.text('Der Clip wurde gelöscht, sein Rückblick aber nicht.'),
      findsOneWidget,
    );
    expect(find.textContaining('secret detail'), findsNothing);
    expect(find.byType(RecordingTile), findsNothing);
  });

  testWidgets('unreadable reviews keep clips visible but not editable', (
    tester,
  ) async {
    addClips(1);
    sessions.listError = const FileSystemException('secret detail');
    await pumpHome(tester);

    expect(find.byType(RecordingTile), findsOneWidget);
    expect(find.textContaining('Rückblicke konnten nicht'), findsOneWidget);

    await tester.tap(find.byType(RecordingTile));
    await tester.pumpAndSettle();
    expect(find.byType(SessionReviewScreen), findsNothing);
    expect(find.textContaining('Der Rückblick zu diesem Clip'), findsOneWidget);
    expect(find.textContaining('secret detail'), findsNothing);
  });

  testWidgets('opening a clip shows its review', (tester) async {
    addClips(1);
    await pumpHome(tester);

    await tester.tap(find.byType(RecordingTile));
    await tester.pumpAndSettle();

    final review = tester.widget<SessionReviewScreen>(
      find.byType(SessionReviewScreen),
    );
    expect(review.attempts.single.session.id, 'session-1');
    expect(review.sessions, same(sessions));
  });

  group('after practice', () {
    Future<void> finishPracticePage(WidgetTester tester, String? result) async {
      Navigator.of(tester.element(find.byType(PracticeScreen))).pop(result);
      await tester.pumpAndSettle();
    }

    Future<void> finishPractice(WidgetTester tester, String? result) async {
      await tester.tap(find.text('1 Minute aufnehmen'));
      await tester.pumpAndSettle();
      await finishPracticePage(tester, result);
    }

    testWidgets('a saved clip gets a session and opens its review', (
      tester,
    ) async {
      await pumpHome(tester);
      recordings.videos.add(clip(1));

      await finishPractice(tester, clip(1).path);

      expect(sessions.sessions.single.recordingName, 'clip-1.mp4');
      expect(find.byType(SessionReviewScreen), findsOneWidget);
    });

    testWidgets('further attempts are added and none is replaced', (
      tester,
    ) async {
      addClips(1);
      await pumpHome(tester);
      await tester.tap(find.byType(RecordingTile));
      await tester.pumpAndSettle();

      for (final number in [2, 3]) {
        await tester.enterText(find.byType(TextField).last, 'Ziel $number');
        await tester.tap(find.text('Speichern und neuen Versuch aufnehmen'));
        await tester.pumpAndSettle();
        final practice = tester.widget<PracticeScreen>(
          find.byType(PracticeScreen),
        );
        expect(practice.topic.title, 'Thema 1');
        expect(practice.goal, 'Ziel $number');

        recordings.videos.insert(0, clip(number));
        await finishPracticePage(tester, clip(number).path);
      }

      final review = tester.widget<SessionReviewScreen>(
        find.byType(SessionReviewScreen),
      );
      expect(review.attempts.map((a) => a.recording.path), [
        clip(1).path,
        clip(2).path,
        clip(3).path,
      ]);
      expect(review.initialIndex, 2);
      expect(review.attempts.map((a) => a.session.goal), [
        null,
        'Ziel 2',
        'Ziel 3',
      ]);

      await tester.tap(find.byTooltip('Diesen Versuch löschen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      expect(find.text('Dein Vorsatz: Ziel 2'), findsOneWidget);
      expect(find.text('3. Versuch'), findsNothing);

      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(RecordingTile), findsOneWidget);
      expect(find.textContaining('2 Versuche'), findsOneWidget);

      await tester.tap(find.byTooltip('Löschen'));
      await tester.pumpAndSettle();
      expect(find.text('Alle 2 Versuche löschen?'), findsOneWidget);
      await tester.tap(find.text('Löschen'));
      await tester.pumpAndSettle();
      expect(recordings.videos, isEmpty);
      expect(sessions.sessions, isEmpty);
    });

    testWidgets('no result saves nothing', (tester) async {
      await pumpHome(tester);

      await finishPractice(tester, null);

      expect(sessions.sessions, isEmpty);
      expect(find.byType(SessionReviewScreen), findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  });

  testWidgets('another topic can be requested', (tester) async {
    await pumpHome(tester);
    final title = find.byWidgetPredicate(
      (widget) =>
          widget is Text &&
          TopicRepository.bundledTopics.any((t) => t.title == widget.data),
    );
    final before = tester.widget<Text>(title).data!;

    await tester.tap(find.text('Anderes Thema'));
    await tester.pumpAndSettle();

    expect(find.text(before), findsNothing);
  });
}
