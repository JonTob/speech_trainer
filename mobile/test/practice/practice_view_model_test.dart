import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:speech_trainer/features/practice/camera_capture_service.dart';
import 'package:speech_trainer/features/practice/practice_view_model.dart';

import 'fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeCameraCaptureService camera;
  late FakeRecordingRepository recordings;
  late DateTime now;
  late PracticeViewModel model;

  setUp(() {
    camera = FakeCameraCaptureService();
    recordings = FakeRecordingRepository();
    now = DateTime(2026);
    model = PracticeViewModel(
      camera: camera,
      recordings: recordings,
      now: () => now,
    );
  });

  var disposedByTest = false;
  setUp(() => disposedByTest = false);
  tearDown(() {
    if (!disposedByTest) model.dispose();
  });

  Future<void> startRecording() async {
    model.initialize();
    await Future<void>.microtask(() {});
    expect(model.cameraReady, isTrue);
    await model.startRecording();
    expect(model.isRecording, isTrue);
  }

  test(
    'recording view model starts, stops, and saves through its services',
    () async {
      await startRecording();
      expect(camera.recording, isTrue);

      await model.stopAndSave();
      expect(model.isRecording, isFalse);
      expect(model.phase, PracticePhase.finished);
      expect(model.savedPath, '/local/clip.mp4');
      expect(camera.recording, isFalse);
    },
  );

  group('stopAndSave', () {
    test('saves the clip even if releasing the camera fails', () async {
      await startRecording();
      camera.disposeError = StateError('release broken');

      await model.stopAndSave();

      expect(recordings.saved, ['temporary.mp4']);
      expect(model.savedPath, '/local/clip.mp4');
      expect(model.actionError, isNull);
    });

    test('does not throw if saving and releasing both fail', () async {
      await startRecording();
      camera.disposeError = StateError('release broken');
      recordings.saveError = StateError('save broken');

      await model.stopAndSave();

      expect(model.actionError, isNotNull);
      expect(model.phase, isNot(PracticePhase.saving));
    });
  });

  group('after a failed save', () {
    const paused = AppLifecycleState.paused;
    const resumed = AppLifecycleState.resumed;
    late Future<void> saving;

    /// Starts a save that fails (or not) once the save gate is completed.
    Future<void> beginSave({required bool fails}) async {
      await startRecording();
      recordings.saveGate = Completer<void>();
      if (fails) recordings.saveError = StateError('save broken');
      saving = model.stopAndSave();
      await pumpEventQueue();
    }

    Future<void> finishSave() async {
      recordings.saveGate!.complete();
      await saving;
      await pumpEventQueue();
    }

    test('the page can record and save again', () async {
      await beginSave(fails: true);
      await finishSave();

      expect(model.actionError, contains('nimm ihn noch einmal auf'));
      expect(recordings.deleted, ['temporary.mp4']);
      expect(model.cameraReady, isTrue);
      expect(camera.initializeCount, 2);
      expect(model.remainingSeconds.value, 60);

      recordings.saveError = null;
      await model.startRecording();
      expect(model.isRecording, isTrue);
      await model.stopAndSave();
      expect(model.savedPath, '/local/clip.mp4');
    });

    test('the remaining time is reset', () async {
      model.initialize();
      await pumpEventQueue();
      await model.startRecording();
      now = now.add(const Duration(seconds: 20));
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      expect(model.remainingSeconds.value, 40);

      recordings.saveError = StateError('save broken');
      await model.stopAndSave();
      expect(model.remainingSeconds.value, 60);
    });

    test('a failed stop restarts the camera, too', () async {
      await startRecording();
      camera.stopError = StateError('stop broken');
      await model.stopAndSave();
      await pumpEventQueue();

      expect(model.actionError, isNotNull);
      expect(recordings.deleted, isEmpty);
      expect(model.cameraReady, isTrue);
      expect(camera.initializeCount, 2);
    });

    test('a failed deletion does not hide the error', () async {
      recordings.deleteError = const FileSystemException('delete broken');
      await beginSave(fails: true);
      await finishSave();

      expect(model.actionError, contains('nicht gespeichert'));
      expect(model.phase, isNot(PracticePhase.saving));
      expect(model.cameraReady, isTrue);
    });

    test('the camera waits for the app to resume', () async {
      await beginSave(fails: true);
      model.didChangeAppLifecycleState(paused);
      await finishSave();
      expect(camera.initializeCount, 1);

      model.didChangeAppLifecycleState(resumed);
      await pumpEventQueue();
      expect(model.cameraReady, isTrue);
      expect(camera.initializeCount, 2);
    });

    test('resuming during the save starts the camera only after it', () async {
      await beginSave(fails: true);
      model.didChangeAppLifecycleState(paused);
      model.didChangeAppLifecycleState(resumed);
      await pumpEventQueue();
      expect(camera.initializeCount, 1);

      await finishSave();
      expect(model.cameraReady, isTrue);
      expect(camera.initializeCount, 2);
    });

    test(
      'resuming while the camera restarts does not start it twice',
      () async {
        await beginSave(fails: true);
        camera.initializeGate = Completer<void>();
        await finishSave();
        model.didChangeAppLifecycleState(resumed);
        camera.initializeGate!.complete();
        await pumpEventQueue();

        expect(model.cameraReady, isTrue);
        expect(camera.initializeCount, 2);
      },
    );

    test('pausing while the camera restarts releases it again', () async {
      await beginSave(fails: true);
      camera.initializeGate = Completer<void>();
      await finishSave();
      model.didChangeAppLifecycleState(paused);
      camera.initializeGate!.complete();
      await pumpEventQueue();
      expect(model.cameraReady, isFalse);

      model.didChangeAppLifecycleState(resumed);
      await pumpEventQueue();
      expect(model.cameraReady, isTrue);
    });

    test('the camera stays off when the page is closed', () async {
      await beginSave(fails: true);
      model.dispose();
      disposedByTest = true;
      await finishSave();

      expect(camera.initializeCount, 1);
      expect(camera.isReady, isFalse);
    });

    test('a successful save never restarts the camera', () async {
      await beginSave(fails: false);
      model.didChangeAppLifecycleState(paused);
      model.didChangeAppLifecycleState(resumed);
      await finishSave();
      model.didChangeAppLifecycleState(resumed);
      await pumpEventQueue();

      expect(model.savedPath, '/local/clip.mp4');
      expect(recordings.deleted, isEmpty);
      expect(camera.initializeCount, 1);
    });
  });

  test('resuming waits until the camera is released', () async {
    model.initialize();
    await pumpEventQueue();
    camera.disposeGate = Completer<void>();

    model.didChangeAppLifecycleState(AppLifecycleState.paused);
    model.didChangeAppLifecycleState(AppLifecycleState.resumed);
    await pumpEventQueue();
    expect(camera.initializeCount, 1);

    camera.disposeGate!.complete();
    await pumpEventQueue();
    expect(camera.initializeCount, 2);
    expect(model.cameraReady, isTrue);
  });

  group('while the recording is starting', () {
    late Future<void> starting;

    Future<void> beginStart() async {
      camera.startGate = Completer<void>();
      model.initialize();
      await pumpEventQueue();
      starting = model.startRecording();
    }

    Future<void> finishStart() async {
      camera.startGate!.complete();
      await starting;
      await pumpEventQueue();
    }

    test('a second start is ignored', () async {
      await beginStart();
      await model.startRecording();
      await finishStart();

      expect(camera.startCount, 1);
      expect(model.isRecording, isTrue);
      expect(model.actionError, isNull);
    });

    test('starting works again after a failed start', () async {
      camera.startError = StateError('start broken');
      model.initialize();
      await pumpEventQueue();
      await model.startRecording();
      expect(model.actionError, isNotNull);

      camera.startError = null;
      await model.startRecording();
      expect(model.isRecording, isTrue);
      expect(model.actionError, isNull);
    });

    test('pausing drops the clip and resuming restarts the camera', () async {
      await beginStart();
      model.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(camera.disposeCount, 0);
      await finishStart();

      expect(model.isRecording, isFalse);
      expect(model.phase, isNot(PracticePhase.finished));
      expect(model.actionError, isNull);
      expect(camera.recording, isFalse);
      expect(camera.isReady, isFalse);
      expect(recordings.saved, isEmpty);
      expect(recordings.deleted, ['temporary.mp4']);

      model.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await pumpEventQueue();
      expect(model.cameraReady, isTrue);
    });

    test('pausing and resuming restarts the camera afterwards', () async {
      await beginStart();
      model.didChangeAppLifecycleState(AppLifecycleState.paused);
      model.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await finishStart();

      expect(model.isRecording, isFalse);
      expect(model.cameraReady, isTrue);
      expect(camera.initializeCount, 2);
    });

    test('closing the page stops the recording and frees the camera', () async {
      await beginStart();
      model.dispose();
      disposedByTest = true;
      await finishStart();

      expect(camera.recording, isFalse);
      expect(camera.isReady, isFalse);
      expect(recordings.deleted, ['temporary.mp4']);
      expect(recordings.saved, isEmpty);
    });
  });

  group('discardRecording', () {
    test('deletes the clip without saving it', () async {
      await startRecording();

      await model.discardRecording();

      expect(recordings.deleted, ['temporary.mp4']);
      expect(recordings.saved, isEmpty);
      expect(model.savedPath, isNull);
      expect(model.phase, PracticePhase.finished);
      expect(model.isRecording, isFalse);
      expect(camera.isReady, isFalse);
    });

    test('does nothing when no recording is running', () async {
      await model.discardRecording();

      expect(model.phase, isNot(PracticePhase.finished));
      expect(recordings.deleted, isEmpty);
    });

    test('is ignored while a save is running', () async {
      await startRecording();
      recordings.saveGate = Completer<void>();
      final saving = model.stopAndSave();

      await model.discardRecording();
      expect(model.phase, PracticePhase.saving);
      recordings.saveGate!.complete();
      await saving;

      expect(recordings.deleted, isEmpty);
      expect(model.savedPath, '/local/clip.mp4');
    });

    test('wins over a save and lifecycle changes that follow it', () async {
      await startRecording();
      camera.stopGate = Completer<void>();
      final discarding = model.discardRecording();

      await model.stopAndSave();
      model.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(camera.disposeCount, 0);
      model.didChangeAppLifecycleState(AppLifecycleState.resumed);
      camera.stopGate!.complete();
      await discarding;
      model.didChangeAppLifecycleState(AppLifecycleState.resumed);

      expect(recordings.saved, isEmpty);
      expect(recordings.deleted, ['temporary.mp4']);
      expect(camera.initializeCount, 1);
    });

    test('stays leavable when stopping the camera fails', () async {
      await startRecording();
      camera.stopError = StateError('stop broken');

      await model.discardRecording();

      expect(model.phase, PracticePhase.finished);
      expect(camera.disposeCount, 1);
      expect(recordings.saved, isEmpty);
    });

    test('stays leavable when deleting the file fails', () async {
      await startRecording();
      recordings.deleteError = const FileSystemException('delete broken');

      await model.discardRecording();

      expect(model.phase, PracticePhase.finished);
    });
  });

  group('auto-stop', () {
    // testWidgets provides the fake timers.
    testWidgets('saves after 60 seconds', (tester) async {
      await startRecording();

      now = now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 1));

      expect(recordings.saved, ['temporary.mp4']);
    });

    testWidgets('does not save after discarding', (tester) async {
      await startRecording();
      await model.discardRecording();

      now = now.add(const Duration(seconds: 60));
      await tester.pump(const Duration(seconds: 1));

      expect(recordings.saved, isEmpty);
      expect(model.savedPath, isNull);
    });
  });

  group('error messages contain no technical details', () {
    void expectReadable(String? message) {
      expect(message, isNotNull);
      expect(
        message,
        isNot(matches(RegExp('SECRET|Exception|Bad state|[()]'))),
      );
    }

    for (final error in [
      CameraException('SECRET_CODE', 'SECRET description'),
      StateError('SECRET state'),
    ]) {
      test('camera start, ${error.runtimeType}', () async {
        camera.initializeError = error;
        model.initialize();
        await pumpEventQueue();
        expectReadable(model.cameraError);
      });

      test('recording start, ${error.runtimeType}', () async {
        camera.startError = error;
        model.initialize();
        await pumpEventQueue();
        await model.startRecording();
        expectReadable(model.actionError);
      });

      test('saving, ${error.runtimeType}', () async {
        await startRecording();
        recordings.saveError = error;
        await model.stopAndSave();
        expectReadable(model.actionError);
        expect(model.phase, isNot(PracticePhase.saving));
      });
    }

    test('missing camera has its own message', () async {
      camera.initializeError = CameraException(
        CameraCaptureService.noCameraCode,
        'SECRET',
      );
      model.initialize();
      await pumpEventQueue();
      expectReadable(model.cameraError);
      expect(model.cameraError, contains('keine Kamera'));
    });
  });
}
