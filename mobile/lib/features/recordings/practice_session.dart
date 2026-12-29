import 'dart:io';

/// A clip with its session.
typedef Attempt = ({File recording, PracticeSession session});

class PracticeSession {
  const PracticeSession({
    required this.id,
    required this.recordingName,
    required this.topicTitle,
    required this.topicCategory,
    required this.createdAt,
    this.focus = '',
    this.wentWell = '',
    this.nextTime = '',
    this.goal,
    String? exerciseId,
  }) : exerciseId = exerciseId ?? id;

  factory PracticeSession.fromJson(Map<String, dynamic> json) =>
      PracticeSession(
        id: json['id'] as String,
        // The first version stored the full path.
        recordingName:
            json['recordingName'] as String? ??
            recordingNameOf(json['recordingPath'] as String),
        topicTitle: json['topicTitle'] as String,
        topicCategory: json['topicCategory'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String),
        focus: json['focus'] as String,
        wentWell: json['wentWell'] as String,
        nextTime: json['nextTime'] as String,
        goal: json['goal'] as String?,
        exerciseId: json['exerciseId'] as String?,
      );

  final String id;

  /// Not the full path, because iOS moves the app's directory on updates.
  final String recordingName;
  final String topicTitle;
  final String topicCategory;
  final DateTime createdAt;
  final String focus;
  final String wentWell;
  final String nextTime;

  /// What the speaker wanted to work on in this attempt.
  final String? goal;

  /// Shared by all attempts at the same topic, the id of the first one.
  final String exerciseId;

  /// What to work on in the next attempt, or null if nothing was noted.
  String? get nextGoal =>
      [nextTime, focus].where((text) => text.isNotEmpty).firstOrNull;

  static String recordingNameOf(String path) =>
      File(path).uri.pathSegments.last;

  bool isFor(File recording) =>
      recordingName == recordingNameOf(recording.path);

  PracticeSession withReview({
    required String focus,
    required String wentWell,
    required String nextTime,
  }) => PracticeSession(
    id: id,
    recordingName: recordingName,
    topicTitle: topicTitle,
    topicCategory: topicCategory,
    createdAt: createdAt,
    focus: focus,
    wentWell: wentWell,
    nextTime: nextTime,
    goal: goal,
    exerciseId: exerciseId,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'recordingName': recordingName,
    'topicTitle': topicTitle,
    'topicCategory': topicCategory,
    'createdAt': createdAt.toIso8601String(),
    'focus': focus,
    'wentWell': wentWell,
    'nextTime': nextTime,
    'goal': goal,
    'exerciseId': exerciseId,
  };
}
