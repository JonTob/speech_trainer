import 'package:camera/camera.dart';

class CameraCaptureService {
  /// [CameraException.code] for devices without a camera.
  static const noCameraCode = 'NoCameraAvailable';

  CameraController? _controller;

  CameraController? get controller => _controller;
  bool get isReady => _controller?.value.isInitialized ?? false;

  Future<void> initialize() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) {
      throw CameraException(noCameraCode, 'No camera available.');
    }
    final controller = CameraController(
      cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      ),
      ResolutionPreset.medium,
    );
    try {
      await controller.initialize();
    } catch (_) {
      await controller.dispose();
      rethrow;
    }
    _controller = controller;
  }

  Future<void> startRecording() => _controller!.startVideoRecording();

  Future<XFile> stopRecording() => _controller!.stopVideoRecording();

  Future<void> dispose() async {
    final controller = _controller;
    _controller = null;
    await controller?.dispose();
  }
}
