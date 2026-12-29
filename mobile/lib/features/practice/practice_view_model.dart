import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../log.dart';
import '../recordings/recording_repository.dart';
import 'camera_capture_service.dart';

enum PracticePhase {
  idle,
  preparingCamera,
  starting,
  recording,
  saving,
  discarding,

  /// The clip was saved or discarded, and the page can close.
  finished,
}

class PracticeViewModel extends ChangeNotifier with WidgetsBindingObserver {
  PracticeViewModel({
    RecordingRepository? recordings,
    CameraCaptureService? camera,
    DateTime Function() now = DateTime.now,
  }) : _recordings = recordings ?? RecordingRepository(),
       _camera = camera ?? CameraCaptureService(),
       _now = now;

  static const maximumDuration = Duration(minutes: 1);

  final RecordingRepository _recordings;
  final CameraCaptureService _camera;
  final DateTime Function() _now;
  final _remainingSeconds = ValueNotifier(maximumDuration.inSeconds);
  Timer? _timer;
  PracticePhase _phase = PracticePhase.idle;
  bool _isInBackground = false;
  bool _startInterrupted = false;
  bool _isDisposed = false;
  String? _cameraError;
  String? _actionError;
  String? _savedPath;

  PracticePhase get phase => _phase;
  bool get isRecording => _phase == PracticePhase.recording;
  bool get cameraReady => _camera.isReady;
  CameraController? get cameraController => _camera.controller;
  ValueListenable<int> get remainingSeconds => _remainingSeconds;
  String? get cameraError => _cameraError;
  String? get actionError => _actionError;

  /// Null if the recording was discarded.
  String? get savedPath => _savedPath;

  void initialize() {
    WidgetsBinding.instance.addObserver(this);
    unawaited(prepareCamera());
  }

  Future<void> prepareCamera() async {
    if (_phase != PracticePhase.idle ||
        _camera.controller != null ||
        _isInBackground ||
        _isDisposed) {
      return;
    }
    _cameraError = null;
    _enter(PracticePhase.preparingCamera);
    try {
      await _camera.initialize();
    } catch (error, stackTrace) {
      logError('Starting the camera failed', error, stackTrace);
      _cameraError = _cameraMessage(
        error is CameraException ? error.code : null,
      );
    }
    if (_isInBackground || _isDisposed) return _restartCamera();
    _enter(PracticePhase.idle);
  }

  static String _cameraMessage(String? code) => switch (code) {
    CameraCaptureService.noCameraCode => 'Dieses Gerät hat keine Kamera.',
    'CameraAccessDenied' || 'CameraAccessDeniedWithoutPrompt' =>
      'Erlaube den Kamerazugriff in den Einstellungen.',
    'AudioAccessDenied' || 'AudioAccessDeniedWithoutPrompt' =>
      'Erlaube den Mikrofonzugriff in den Einstellungen.',
    _ =>
      'Die Kamera konnte nicht gestartet werden. Schließe andere Kamera-Apps und versuche es erneut.',
  };

  Future<void> startRecording() async {
    if (_phase != PracticePhase.idle || !cameraReady) return;
    _startInterrupted = false;
    _actionError = null;
    _enter(PracticePhase.starting);
    try {
      await _camera.startRecording();
    } catch (error, stackTrace) {
      logError('Starting the recording failed', error, stackTrace);
      if (_startInterrupted || _isDisposed) {
        await _restartCamera();
      } else {
        _actionError =
            'Die Aufnahme konnte nicht gestartet werden. Versuche es erneut.';
        _enter(PracticePhase.idle);
      }
      return;
    }
    if (_startInterrupted || _isDisposed) {
      await _stopAndDelete();
      await _restartCamera();
      return;
    }
    _startCountdown();
    _enter(PracticePhase.recording);
  }

  void _startCountdown() {
    final start = _now();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      final elapsed = _now().difference(start).inSeconds;
      _remainingSeconds.value = max(0, maximumDuration.inSeconds - elapsed);
      if (_remainingSeconds.value == 0) unawaited(stopAndSave());
    });
  }

  Future<void> stopAndSave() async {
    if (!isRecording) return;
    _timer?.cancel();
    _enter(PracticePhase.saving);
    XFile? recording;
    try {
      recording = await _camera.stopRecording();
      _savedPath = await _recordings.save(recording);
    } catch (error, stackTrace) {
      logError('Saving the recording failed', error, stackTrace);
      _actionError =
          'Der Clip konnte nicht gespeichert werden. Prüfe den freien Speicherplatz und nimm ihn noch einmal auf.';
      if (recording != null) await _delete(recording);
      if (!_isDisposed) _remainingSeconds.value = maximumDuration.inSeconds;
      await _restartCamera();
      return;
    }
    await _releaseCamera();
    _enter(PracticePhase.finished);
  }

  Future<void> discardRecording() async {
    if (!isRecording) return;
    _timer?.cancel();
    _enter(PracticePhase.discarding);
    await _stopAndDelete();
    await _releaseCamera();
    _enter(PracticePhase.finished);
  }

  Future<void> _stopAndDelete() async {
    try {
      await _delete(await _camera.stopRecording());
    } catch (error, stackTrace) {
      logError('Stopping the recording failed', error, stackTrace);
    }
  }

  Future<void> _delete(XFile recording) async {
    try {
      await _recordings.delete(recording.path);
    } on FileSystemException catch (error, stackTrace) {
      logError('Deleting the recording failed', error, stackTrace);
    }
  }

  /// Prepares the camera again, or once the app is back in the foreground.
  Future<void> _restartCamera() async {
    // Releasing closes every open camera, so a new one has to wait for it.
    _enter(PracticePhase.preparingCamera);
    await _releaseCamera();
    _enter(PracticePhase.idle);
    unawaited(prepareCamera());
  }

  Future<void> _releaseCamera() async {
    try {
      await _camera.dispose();
    } catch (error, stackTrace) {
      logError('Releasing the camera failed', error, stackTrace);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive || AppLifecycleState.paused:
        _isInBackground = true;
        _startInterrupted = true;
        if (isRecording) unawaited(stopAndSave());
        if (_phase == PracticePhase.idle) unawaited(_restartCamera());
      case AppLifecycleState.resumed:
        _isInBackground = false;
        unawaited(prepareCamera());
      case AppLifecycleState.hidden || AppLifecycleState.detached:
        break;
    }
  }

  void _enter(PracticePhase phase) {
    _phase = phase;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    // While starting, startRecording releases the camera once it can be stopped.
    if (_phase != PracticePhase.starting) unawaited(_releaseCamera());
    _remainingSeconds.dispose();
    super.dispose();
  }
}
