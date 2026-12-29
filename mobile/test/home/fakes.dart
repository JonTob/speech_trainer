import 'dart:io';

import 'package:speech_trainer/features/recordings/practice_session.dart';
import 'package:speech_trainer/features/recordings/recording_repository.dart';
import 'package:speech_trainer/features/recordings/session_repository.dart';

class FakeRecordingRepository extends RecordingRepository {
  FakeRecordingRepository([Iterable<File> videos = const []])
    : videos = [...videos];

  final List<File> videos;
  void Function()? onDelete;
  Object? listError;
  Object? deleteError;
  int cleanups = 0;
  Future<void> Function()? onCleanup;

  @override
  Future<void> deleteCameraLeftovers() async {
    cleanups++;
    await onCleanup?.call();
  }

  @override
  Future<List<File>> list() async {
    if (listError case final error?) throw error;
    return [...videos];
  }

  @override
  Future<void> delete(String path) async {
    onDelete?.call();
    if (deleteError case final error?) throw error;
    videos.removeWhere((video) => video.path == path);
  }
}

class FakeSessionRepository extends SessionRepository {
  FakeSessionRepository([Iterable<PracticeSession> sessions = const []])
    : sessions = [...sessions];

  final List<PracticeSession> sessions;
  Object? listError;
  Object? saveError;
  void Function()? onDelete;

  Object? deleteError;

  @override
  Future<List<PracticeSession>> list() async {
    if (listError case final error?) throw error;
    return [...sessions];
  }

  @override
  Future<void> save(PracticeSession session) async {
    if (saveError case final error?) throw error;
    sessions
      ..removeWhere((item) => item.id == session.id)
      ..insert(0, session);
  }

  @override
  Future<void> deleteFor(File recording) async {
    onDelete?.call();
    if (deleteError case final error?) throw error;
    sessions.removeWhere((session) => session.isFor(recording));
  }
}

File clip(int number) => File('/recordings/clip-$number.mp4');

PracticeSession sessionFor(int number, {DateTime? createdAt}) =>
    PracticeSession(
      id: 'session-$number',
      recordingName: 'clip-$number.mp4',
      topicTitle: 'Thema $number',
      topicCategory: 'Test',
      createdAt: createdAt ?? DateTime(2026, 1, number, 8, 5),
      focus: 'Sprechtempo',
      wentWell: '',
      nextTime: '',
    );
