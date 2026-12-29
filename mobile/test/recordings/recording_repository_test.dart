import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/recordings/practice_session.dart';
import 'package:speech_trainer/features/recordings/recording_repository.dart';

void main() {
  final now = DateTime(2026, 3, 4, 5, 6, 7, 8);
  late Directory root;
  late RecordingRepository repository;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('recordings_test');
    await Directory('${root.path}/documents').create();
    await Directory('${root.path}/cache').create();
    repository = RecordingRepository(
      documentsDirectory: () async => Directory('${root.path}/documents'),
      temporaryDirectory: () async => Directory('${root.path}/cache'),
      now: () => now,
    );
  });

  tearDown(() => root.delete(recursive: true));

  Future<File> createFile(String path) async {
    final file = File('${root.path}/$path');
    await file.create(recursive: true);
    return file.writeAsString('video');
  }

  test('save moves the recording out of the cache', () async {
    final source = await createFile('cache/clip.mp4');

    final savedPath = await repository.save(XFile(source.path));

    expect(savedPath, endsWith('/recordings/practice_20260304_050607_008.mp4'));
    expect(await File(savedPath).readAsString(), 'video');
    expect(await source.exists(), isFalse);
  });

  test('lists only videos, newest first', () async {
    expect(await repository.list(), isEmpty);
    for (final name in [
      'practice_20260102_080000_000.mp4',
      'practice_20260301_080000_000.mp4',
      'practice_20251231_235959_999.mp4',
      'notes.txt',
    ]) {
      await createFile('documents/recordings/$name');
    }

    final files = await repository.list();

    expect(files.map((file) => PracticeSession.recordingNameOf(file.path)), [
      'practice_20260301_080000_000.mp4',
      'practice_20260102_080000_000.mp4',
      'practice_20251231_235959_999.mp4',
    ]);
  });

  test('delete removes a recording', () async {
    final source = await createFile('cache/clip.mp4');

    await repository.delete(await repository.save(XFile(source.path)));

    expect(await repository.list(), isEmpty);
  });

  test('deleteCameraLeftovers removes only old camera files', () async {
    Future<File> createAged(String name, Duration age) async {
      final file = await createFile('cache/$name');
      await file.setLastModified(now.subtract(age));
      return file;
    }

    const day = Duration(days: 1);
    final leftovers = [
      await createAged('REC123.temp', day),
      await createAged('REC-456.temp', day),
    ];
    final others = [
      await createAged('REC789.temp', const Duration(minutes: 4)),
      await createAged('REC123.mp4', day),
      await createAged('other.temp', day),
      await createAged('subfolder/REC123.temp', day),
    ];

    await repository.deleteCameraLeftovers();

    for (final file in leftovers) {
      expect(await file.exists(), isFalse, reason: file.path);
    }
    for (final file in others) {
      expect(await file.exists(), isTrue, reason: file.path);
    }
  });
}
