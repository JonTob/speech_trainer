import 'dart:async';

import 'package:camera/camera.dart';
import 'package:speech_trainer/features/practice/camera_capture_service.dart';
import 'package:speech_trainer/features/recordings/recording_repository.dart';

class FakeCameraCaptureService extends CameraCaptureService {
  CameraController? _controller;
  bool recording = false;
  int initializeCount = 0;
  int startCount = 0;
  int disposeCount = 0;
  Object? initializeError;
  Object? startError;
  Object? stopError;
  Object? disposeError;

  // Hold back the call until the test completes them.
  Completer<void>? startGate;
  Completer<void>? stopGate;
  Completer<void>? initializeGate;
  Completer<void>? disposeGate;

  @override
  CameraController? get controller => _controller;

  @override
  bool get isReady => _controller != null;

  @override
  Future<void> initialize() async {
    initializeCount++;
    await initializeGate?.future;
    if (initializeError case final error?) throw error;
    // Never initialized, so it does not touch the camera plugin.
    _controller = CameraController(
      const CameraDescription(
        name: 'fake',
        lensDirection: CameraLensDirection.front,
        sensorOrientation: 0,
      ),
      ResolutionPreset.medium,
    );
  }

  @override
  Future<void> startRecording() async {
    startCount++;
    await startGate?.future;
    if (startError case final error?) throw error;
    recording = true;
  }

  @override
  Future<XFile> stopRecording() async {
    await stopGate?.future;
    if (stopError case final error?) throw error;
    recording = false;
    return XFile('temporary.mp4');
  }

  @override
  Future<void> dispose() async {
    disposeCount++;
    _controller = null;
    await disposeGate?.future;
    if (disposeError case final error?) throw error;
  }
}

class FakeRecordingRepository extends RecordingRepository {
  final saved = <String>[];
  final deleted = <String>[];
  Object? saveError;
  Object? deleteError;

  Completer<void>? saveGate;

  @override
  Future<String> save(XFile recording) async {
    await saveGate?.future;
    if (saveError case final error?) throw error;
    saved.add(recording.path);
    return '/local/clip.mp4';
  }

  @override
  Future<void> delete(String path) async {
    deleted.add(path);
    if (deleteError case final error?) throw error;
  }
}
