import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/practice/practice_screen.dart';
import 'package:speech_trainer/features/practice/practice_view_model.dart';
import 'package:speech_trainer/features/topics/topic.dart';

import 'fakes.dart';

void main() {
  late FakeCameraCaptureService camera;
  late FakeRecordingRepository recordings;
  late DateTime now;
  late List<String?> results;

  setUp(() {
    camera = FakeCameraCaptureService();
    recordings = FakeRecordingRepository();
    now = DateTime(2026);
    results = [];
  });

  Finder inDialog(String text) =>
      find.descendant(of: find.byType(AlertDialog), matching: find.text(text));

  /// Opens the page above two others, so that popping too much is noticed.
  Future<void> openAndRecord(WidgetTester tester) async {
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(navigatorKey: navigator, home: const Text('Start')),
    );
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Aufrufer')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    unawaited(
      navigator.currentState!
          .push<String>(
            MaterialPageRoute(
              builder:
                  (_) => PracticeScreen(
                    topic: const Topic(title: 'Thema', category: 'Test'),
                    viewModel: PracticeViewModel(
                      camera: camera,
                      recordings: recordings,
                      now: () => now,
                    ),
                  ),
            ),
          )
          .then(results.add),
    );
    await tester.pumpAndSettle();
    expect(find.text('Verwerfen'), findsNothing);
    await tester.tap(find.text('Aufnahme starten'));
    await tester.pumpAndSettle();
    expect(find.text('Beenden und speichern'), findsOneWidget);
  }

  Future<void> triggerAutoStop(WidgetTester tester) async {
    now = now.add(const Duration(seconds: 60));
    await tester.pump(const Duration(seconds: 1));
  }

  void expectClosedWith(String? result) {
    expect(results, [result]);
    expect(find.text('Aufrufer'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  }

  testWidgets('a goal replaces the general advice', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: PracticeScreen(
          topic: const Topic(title: 'Thema', category: 'Test'),
          goal: 'Mehr Pausen',
          viewModel: PracticeViewModel(camera: camera, recordings: recordings),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dein Vorsatz: Mehr Pausen'), findsOneWidget);
    expect(find.textContaining('Sag deine Kernaussage'), findsNothing);
  });

  testWidgets('discarding asks first and closes without a result', (
    tester,
  ) async {
    await openAndRecord(tester);

    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('Aufnahme beenden?'), findsOneWidget);
    expect(recordings.deleted, isEmpty);

    await tester.tap(inDialog('Verwerfen'));
    await tester.pumpAndSettle();
    expectClosedWith(null);
    expect(recordings.deleted, ['temporary.mp4']);
    expect(recordings.saved, isEmpty);
  });

  testWidgets('cancelling the confirmation keeps recording', (tester) async {
    await openAndRecord(tester);

    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Weiter aufnehmen'));
    await tester.pumpAndSettle();

    expect(find.text('Beenden und speichern'), findsOneWidget);
    expect(recordings.deleted, isEmpty);
    expect(results, isEmpty);
  });

  testWidgets('the back dialog can discard', (tester) async {
    await openAndRecord(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(inDialog('Weiter aufnehmen'), findsOneWidget);
    expect(inDialog('Speichern'), findsOneWidget);
    await tester.tap(inDialog('Verwerfen'));
    await tester.pumpAndSettle();

    expectClosedWith(null);
    expect(recordings.saved, isEmpty);
  });

  testWidgets('the back dialog can stop and save', (tester) async {
    await openAndRecord(tester);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Speichern'));
    await tester.pumpAndSettle();

    expectClosedWith('/local/clip.mp4');
  });

  testWidgets('auto-stop closes an open dialog and returns the clip', (
    tester,
  ) async {
    await openAndRecord(tester);
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();

    await triggerAutoStop(tester);
    await tester.pumpAndSettle();

    expectClosedWith('/local/clip.mp4');
    expect(recordings.deleted, isEmpty);
  });

  testWidgets('a failing camera stop still closes the page', (tester) async {
    await openAndRecord(tester);
    camera.stopError = StateError('stop broken');

    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    await tester.tap(inDialog('Verwerfen'));
    await tester.pumpAndSettle();

    expectClosedWith(null);
  });

  testWidgets('after a failed save the page explains it and can record again', (
    tester,
  ) async {
    await openAndRecord(tester);
    recordings.saveError = StateError('SECRET');
    await tester.tap(find.text('Beenden und speichern'));
    await tester.pumpAndSettle();

    expect(find.textContaining('nicht gespeichert werden'), findsOneWidget);
    expect(find.textContaining('SECRET'), findsNothing);
    expect(find.textContaining('Kamera wird vorbereitet'), findsNothing);
    expect(results, isEmpty);

    recordings.saveError = null;
    await tester.tap(find.text('Aufnahme starten'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beenden und speichern'));
    await tester.pumpAndSettle();
    expectClosedWith('/local/clip.mp4');
  });

  for (final (name, size, textScale) in [
    ('in landscape', const Size(740, 360), 1.0),
    ('on a small screen', const Size(320, 568), 1.0),
    ('with a large font', const Size(360, 740), 2.0),
  ]) {
    testWidgets('fits $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      camera.initializeError = StateError('camera broken');

      await tester.pumpWidget(
        MaterialApp(
          home: PracticeScreen(
            topic: const Topic(
              title: 'Sollten Städte mehr Platz für Menschen schaffen?',
              category: 'Debatte',
            ),
            viewModel: PracticeViewModel(
              camera: camera,
              recordings: recordings,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      camera.initializeError = null;
      await tester.ensureVisible(find.text('Erneut versuchen'));
      await tester.pump();
      await tester.tap(find.text('Erneut versuchen'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Aufnahme starten'));
      await tester.pump();
      await tester.tap(find.text('Aufnahme starten'));
      await tester.pumpAndSettle();

      expect(find.text('Beenden und speichern'), findsOneWidget);
    });
  }
}
