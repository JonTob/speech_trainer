import 'dart:io';

import 'package:camera/camera.dart';
import 'package:path_provider/path_provider.dart';

import 'practice_session.dart';

class RecordingRepository {
  RecordingRepository({
    Future<Directory> Function() documentsDirectory =
        getApplicationDocumentsDirectory,
    Future<Directory> Function() temporaryDirectory = getTemporaryDirectory,
    DateTime Function() now = DateTime.now,
  }) : _documentsDirectory = documentsDirectory,
       _temporaryDirectory = temporaryDirectory,
       _now = now;

  final Future<Directory> Function() _documentsDirectory;
  final Future<Directory> Function() _temporaryDirectory;
  final DateTime Function() _now;

  Future<Directory> _recordingsDirectory() async {
    final documents = await _documentsDirectory();
    return Directory('${documents.path}/recordings').create();
  }

  /// Moves a recording out of the camera's cache and returns its new path.
  Future<String> save(XFile recording) async {
    final directory = await _recordingsDirectory();
    final target = '${directory.path}/${_fileName(_now())}';
    await File(recording.path).rename(target);
    return target;
  }

  /// Newest first; the file names start with the date.
  Future<List<File>> list() async {
    final directory = await _recordingsDirectory();
    final entries = await directory.list().toList();
    return entries
        .whereType<File>()
        .where((file) => file.path.endsWith('.mp4'))
        .toList()
      ..sort((a, b) => b.path.compareTo(a.path));
  }

  Future<void> delete(String path) => File(path).delete();

  /// Deletes videos the camera plugin left in Android's cache because the app
  /// was killed while recording.
  Future<void> deleteCameraLeftovers() async {
    final directory = await _temporaryDirectory();
    final cameraFile = RegExp(r'^REC-?\d+\.temp$');
    // Recordings last a minute at most, so older files are not in use.
    final limit = _now().subtract(const Duration(minutes: 5));
    await for (final entry in directory.list(followLinks: false)) {
      if (entry is File &&
          cameraFile.hasMatch(PracticeSession.recordingNameOf(entry.path)) &&
          (await entry.lastModified()).isBefore(limit)) {
        await entry.delete();
      }
    }
  }

  static String _fileName(DateTime time) {
    final digits = time.toIso8601String().replaceAll(RegExp('[^0-9]'), '');
    final date = digits.substring(0, 8);
    final clock = digits.substring(8, 14);
    return 'practice_${date}_${clock}_${digits.substring(14, 17)}.mp4';
  }
}
