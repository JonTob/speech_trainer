import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../log.dart';
import 'practice_session.dart';

class SessionRepository {
  SessionRepository({
    Future<Directory> Function() documentsDirectory =
        getApplicationDocumentsDirectory,
  }) : _documentsDirectory = documentsDirectory;

  final Future<Directory> Function() _documentsDirectory;
  Future<void> _lastUpdate = Future.value();

  Future<File> _file() async {
    final documents = await _documentsDirectory();
    return File('${documents.path}/practice_sessions.json');
  }

  Future<List<PracticeSession>> list() async {
    final file = await _file();
    if (!await file.exists()) return [];
    final sessions = <PracticeSession>[];
    var isDamaged = false;
    try {
      for (final entry in jsonDecode(await file.readAsString()) as List) {
        try {
          sessions.add(PracticeSession.fromJson(entry as Map<String, dynamic>));
        } catch (error, stackTrace) {
          logError('Reading a review failed', error, stackTrace);
          isDamaged = true;
        }
      }
    } catch (error, stackTrace) {
      logError('Reading the reviews failed', error, stackTrace);
      isDamaged = true;
    }
    // The next save drops whatever could not be read.
    if (isDamaged) await file.copy('${file.path}.corrupt');
    return sessions;
  }

  Future<void> save(PracticeSession session) => _update(
    (sessions) => [session, ...sessions.where((item) => item.id != session.id)],
  );

  Future<void> deleteFor(File recording) => _update(
    (sessions) => [...sessions.where((session) => !session.isFor(recording))],
  );

  /// Runs updates one after another, because each rewrites the whole file.
  Future<void> _update(
    List<PracticeSession> Function(List<PracticeSession>) change,
  ) {
    final update = _lastUpdate.then((_) async {
      final sessions = change(await list());
      final file = await _file();
      final temporary = File('${file.path}.tmp');
      await temporary.writeAsString(jsonEncode(sessions), flush: true);
      await temporary.rename(file.path);
    });
    _lastUpdate = update.catchError((_) {});
    return update;
  }
}
