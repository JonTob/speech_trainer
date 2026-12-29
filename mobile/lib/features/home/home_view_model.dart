import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../log.dart';
import '../recordings/practice_session.dart';
import '../recordings/recording_repository.dart';
import '../recordings/session_repository.dart';
import '../topics/topic.dart';
import '../topics/topic_repository.dart';

enum DeleteResult { deleted, reviewRemains, failed }

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required TopicRepository topics,
    required RecordingRepository recordings,
    required SessionRepository sessions,
    DateTime Function() now = DateTime.now,
  }) : _topics = topics,
       _recordings = recordings,
       _sessions = sessions,
       _now = now,
       _topic = topics.randomTopic();

  final TopicRepository _topics;
  final RecordingRepository _recordings;
  final SessionRepository _sessions;
  final DateTime Function() _now;

  Topic _topic;
  List<File> _videos = const [];
  List<PracticeSession> _practiceSessions = const [];
  bool _videosFailed = false;
  bool _sessionsFailed = false;
  bool _isDisposed = false;

  Topic get topic => _topic;
  List<File> get videos => _videos;

  /// The clips grouped by exercise, in both levels newest first.
  List<List<File>> get exercises {
    final groups = <String, List<File>>{};
    for (final video in _videos) {
      final id = _storedSessionFor(video)?.exerciseId ?? video.path;
      groups.putIfAbsent(id, () => []).add(video);
    }
    return [...groups.values];
  }

  int get practiceCount =>
      {for (final session in _practiceSessions) session.exerciseId}.length;

  String? get loadError {
    if (_videosFailed) return 'Die Aufnahmen konnten nicht geladen werden.';
    if (_sessionsFailed) return 'Die Rückblicke konnten nicht geladen werden.';
    return null;
  }

  /// Consecutive days with practice, up to today or yesterday.
  int get currentStreak {
    final practicedDays = {
      for (final session in _practiceSessions) _calendarDay(session.createdAt),
    };
    var day = _calendarDay(_now());
    if (!practicedDays.contains(day)) day = _previousDay(day);
    var streak = 0;
    while (practicedDays.contains(day)) {
      streak++;
      day = _previousDay(day);
    }
    return streak;
  }

  /// The local date in UTC, where every day has 24 hours. Local days do not
  /// when the clocks change.
  static DateTime _calendarDay(DateTime time) {
    final local = time.toLocal();
    return DateTime.utc(local.year, local.month, local.day);
  }

  static DateTime _previousDay(DateTime day) =>
      day.subtract(const Duration(days: 1));

  void initialize() {
    unawaited(_topics.refresh());
    unawaited(load());
    unawaited(_deleteCameraLeftovers());
  }

  Future<void> _deleteCameraLeftovers() async {
    try {
      await _recordings.deleteCameraLeftovers();
    } on FileSystemException catch (error, stackTrace) {
      logError('Deleting leftover camera files failed', error, stackTrace);
    }
  }

  void newTopic() {
    _topic = _topics.randomTopic(current: _topic);
    _notifyListeners();
    unawaited(_topics.refresh());
  }

  Future<void> load() => Future.wait([_loadVideos(), loadSessions()]);

  Future<void> _loadVideos() async {
    try {
      _videos = await _recordings.list();
      _videosFailed = false;
    } catch (error, stackTrace) {
      logError('Loading the clips failed', error, stackTrace);
      _videosFailed = true;
    }
    _notifyListeners();
  }

  /// Returns whether loading succeeded.
  Future<bool> loadSessions() async {
    try {
      _practiceSessions = await _sessions.list();
      _sessionsFailed = false;
    } catch (error, stackTrace) {
      logError('Loading the reviews failed', error, stackTrace);
      _sessionsFailed = true;
    }
    _notifyListeners();
    return !_sessionsFailed;
  }

  /// Stores a session for the clip, so that it counts even without a review.
  Future<PracticeSession> savePractice(
    File video,
    Topic topic, {
    PracticeSession? previous,
  }) async {
    final session = _newSession(video, topic, previous: previous);
    try {
      await _sessions.save(session);
    } catch (error, stackTrace) {
      // Saving the review stores the session as well.
      logError('Saving the session failed', error, stackTrace);
    }
    await load();
    return session;
  }

  /// Tries every clip and returns the worst result.
  Future<DeleteResult> deleteClips(List<File> videos) async {
    var result = DeleteResult.deleted;
    for (final video in videos) {
      try {
        await _recordings.delete(video.path);
      } catch (error, stackTrace) {
        logError('Deleting the clip failed', error, stackTrace);
        result = DeleteResult.failed;
        continue;
      }
      try {
        await _sessions.deleteFor(video);
      } catch (error, stackTrace) {
        logError('Deleting the review failed', error, stackTrace);
        if (result == DeleteResult.deleted) result = DeleteResult.reviewRemains;
      }
    }
    await load();
    return result;
  }

  PracticeSession sessionFor(File video) =>
      _storedSessionFor(video) ??
      _newSession(
        video,
        const Topic(title: 'Freies Sprechen', category: 'Sprechübung'),
      );

  PracticeSession? _storedSessionFor(File video) =>
      _practiceSessions.where((session) => session.isFor(video)).firstOrNull;

  /// All attempts of the same exercise whose clips still exist, oldest first.
  List<Attempt> attemptsWith(Attempt attempt) => [
    // Taken as given, because storing its session may have failed.
    attempt,
    for (final video in _videos)
      if (_storedSessionFor(video) case final session?
          when session.exerciseId == attempt.session.exerciseId &&
              session.id != attempt.session.id)
        (recording: video, session: session),
  ]..sort((a, b) => a.session.createdAt.compareTo(b.session.createdAt));

  PracticeSession _newSession(
    File video,
    Topic topic, {
    PracticeSession? previous,
  }) {
    final now = _now();
    return PracticeSession(
      id: now.microsecondsSinceEpoch.toString(),
      recordingName: PracticeSession.recordingNameOf(video.path),
      topicTitle: topic.title,
      topicCategory: topic.category,
      createdAt: now,
      goal: previous?.nextGoal,
      exerciseId: previous?.exerciseId,
    );
  }

  String titleFor(File video) =>
      _storedSessionFor(video)?.topicTitle ?? 'Clip ohne Rückblick';

  String subtitleFor(List<File> exercise) {
    final session = _storedSessionFor(exercise.first);
    if (session == null) return 'Thema unbekannt';
    final date = session.createdAt.toLocal();
    String pad(int value) => value.toString().padLeft(2, '0');
    final day = '${pad(date.day)}.${pad(date.month)}.${date.year}';
    final time = '${pad(date.hour)}:${pad(date.minute)}';
    return [
      day,
      time,
      if (exercise.length > 1) '${exercise.length} Versuche',
      if (session.focus.isNotEmpty) session.focus,
    ].join(', ');
  }

  void _notifyListeners() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
