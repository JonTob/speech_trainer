import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/recordings/practice_session.dart';
import 'package:speech_trainer/features/recordings/session_repository.dart';
import 'package:speech_trainer/features/recordings/session_review_screen.dart';
// Comes with video_player and is needed only to replace the native player.
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

void main() {
  const playerFailedHint = 'Dieser Clip kann nicht geöffnet werden.';

  final session = PracticeSession(
    id: 'session-1',
    recordingName: 'clip.mp4',
    topicTitle: 'Was bedeutet Zusammenarbeit?',
    topicCategory: 'Arbeit',
    createdAt: DateTime.utc(2026, 10, 4, 12, 30),
    focus: 'Blickkontakt',
    wentWell: 'Alter Text',
    nextTime: 'Eine längere Pause.',
  );

  late _FakeVideoPlayerPlatform platform;
  late _FakeSessionRepository sessions;
  bool? result;

  setUp(() {
    final originalPlatform = VideoPlayerPlatform.instance;
    addTearDown(() => VideoPlayerPlatform.instance = originalPlatform);
    platform = _FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = platform;
    sessions = _FakeSessionRepository();
    result = null;
  });

  Future<void> openReview(WidgetTester tester) async {
    // Tall enough to show the whole form without scrolling.
    tester.view.physicalSize = const Size(800, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder:
              (context) => TextButton(
                onPressed: () async {
                  result = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder:
                          (_) => SessionReviewScreen(
                            recording: File('/data/recordings/clip.mp4'),
                            session: session,
                            sessions: sessions,
                          ),
                    ),
                  );
                },
                child: const Text('Öffnen'),
              ),
        ),
      ),
    );
    await tester.tap(find.text('Öffnen'));
    await tester.pumpAndSettle();
  }

  Future<void> tapSave(WidgetTester tester) async {
    await tester.tap(find.text('Rückblick speichern'));
    await tester.pumpAndSettle();
  }

  testWidgets('saves focus and trimmed texts and pops true', (tester) async {
    await openReview(tester);
    expect(find.text(playerFailedHint), findsNothing);
    expect(find.byTooltip('Abspielen'), findsOneWidget);

    await tester.tap(find.text('Sprechtempo'));
    await tester.enterText(find.byType(TextField).first, '  Klarer Anfang. ');
    await tester.enterText(find.byType(TextField).last, ' Mehr Pausen.\n');
    await tapSave(tester);

    final saved = sessions.saved.single;
    expect(saved.recordingName, 'clip.mp4');
    expect(saved.topicTitle, 'Was bedeutet Zusammenarbeit?');
    expect(saved.topicCategory, 'Arbeit');
    expect(saved.focus, 'Sprechtempo');
    expect(saved.wentWell, 'Klarer Anfang.');
    expect(saved.nextTime, 'Mehr Pausen.');
    expect(result, isTrue);
    expect(find.byType(SessionReviewScreen), findsNothing);
  });

  testWidgets('editing keeps id and creation date', (tester) async {
    await openReview(tester);

    await tester.enterText(find.text('Alter Text'), 'Neuer Text');
    await tapSave(tester);

    final saved = sessions.saved.single;
    expect(saved.id, session.id);
    expect(saved.createdAt, session.createdAt);
    expect(saved.focus, 'Blickkontakt');
    expect(saved.wentWell, 'Neuer Text');
    expect(saved.nextTime, 'Eine längere Pause.');
    expect(result, isTrue);
  });

  testWidgets('a failed save shows a message and allows a retry', (
    tester,
  ) async {
    sessions.saveError = const FileSystemException('disk full', '/secret/path');
    await openReview(tester);

    await tapSave(tester);

    expect(
      find.text('Der Rückblick konnte nicht gespeichert werden.'),
      findsOneWidget,
    );
    expect(find.textContaining('disk full'), findsNothing);
    expect(find.textContaining('Exception'), findsNothing);
    expect(find.byType(SessionReviewScreen), findsOneWidget);

    sessions.saveError = null;
    await tapSave(tester);

    expect(sessions.saved, hasLength(1));
    expect(result, isTrue);
  });

  testWidgets('an unplayable video shows a hint', (tester) async {
    platform.playable = false;
    await openReview(tester);

    expect(find.text(playerFailedHint), findsOneWidget);
    expect(find.byTooltip('Abspielen'), findsNothing);
  });
}

class _FakeSessionRepository extends SessionRepository {
  final saved = <PracticeSession>[];
  Object? saveError;

  @override
  Future<void> save(PracticeSession session) async {
    if (saveError case final error?) throw error;
    saved.add(session);
  }
}

class _FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  bool playable = true;

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => 1;

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      playable
          ? Stream.value(
            VideoEvent(
              eventType: VideoEventType.initialized,
              duration: const Duration(seconds: 5),
              size: const Size(160, 90),
            ),
          )
          : Stream.error(
            PlatformException(code: 'VideoError', message: 'cannot open'),
          );

  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();

  @override
  Future<void> setLooping(int playerId, bool looping) async {}

  @override
  Future<void> setVolume(int playerId, double volume) async {}

  @override
  Future<void> pause(int playerId) async {}

  @override
  Future<void> dispose(int playerId) async {}
}
