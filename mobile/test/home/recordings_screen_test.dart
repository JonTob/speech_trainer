import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/home/home_view_model.dart';
import 'package:speech_trainer/features/home/recordings_screen.dart';
import 'package:speech_trainer/features/recordings/recording_tile.dart';
import 'package:speech_trainer/features/topics/topic_repository.dart';

import 'fakes.dart';

void main() {
  testWidgets('builds clips lazily and reports the chosen one', (tester) async {
    final model = HomeViewModel(
      topics: TopicRepository(),
      recordings: FakeRecordingRepository([
        for (var number = 1; number <= 100; number++) clip(number),
      ]),
      sessions: FakeSessionRepository([
        for (var number = 1; number <= 100; number++) sessionFor(number),
      ]),
    );
    addTearDown(model.dispose);
    await model.load();
    final opened = <List<File>>[];
    final deleted = <List<File>>[];

    await tester.pumpWidget(
      MaterialApp(
        home: RecordingsScreen(
          viewModel: model,
          onOpen: opened.add,
          onDelete: deleted.add,
        ),
      ),
    );
    expect(tester.widgetList(find.byType(RecordingTile)).length, lessThan(30));

    await tester.scrollUntilVisible(find.text('Thema 100'), 500);
    await tester.pumpAndSettle();
    final last = find.widgetWithText(RecordingTile, 'Thema 100');
    await tester.tap(last);
    await tester.tap(
      find.descendant(of: last, matching: find.byTooltip('Löschen')),
    );

    expect(opened.single.single.path, clip(100).path);
    expect(deleted.single.single.path, clip(100).path);
  });

  testWidgets('says so when the last clip is gone', (tester) async {
    final model = HomeViewModel(
      topics: TopicRepository(),
      recordings: FakeRecordingRepository([clip(1)]),
      sessions: FakeSessionRepository(),
    );
    addTearDown(model.dispose);
    await model.load();
    await tester.pumpWidget(
      MaterialApp(
        home: RecordingsScreen(
          viewModel: model,
          onOpen: (_) {},
          onDelete: model.deleteClips,
        ),
      ),
    );

    await tester.tap(find.byTooltip('Löschen'));
    await tester.pumpAndSettle();

    expect(find.byType(RecordingTile), findsNothing);
    expect(find.text('Noch keine Clips.'), findsOneWidget);
  });
}
