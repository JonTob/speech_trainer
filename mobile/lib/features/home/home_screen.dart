import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../practice/practice_screen.dart';
import '../recordings/practice_session.dart';
import '../recordings/recording_repository.dart';
import '../recordings/session_repository.dart';
import '../recordings/session_review_screen.dart';
import '../topics/topic.dart';
import '../topics/topic_repository.dart';
import 'home_view_model.dart';
import 'recordings_screen.dart';
import 'recordings_section.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({this.topics, this.recordings, this.sessions, super.key});

  final TopicRepository? topics;
  final RecordingRepository? recordings;
  final SessionRepository? sessions;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final _sessions = widget.sessions ?? SessionRepository();
  late final _model = HomeViewModel(
    topics: widget.topics ?? TopicRepository(),
    recordings: widget.recordings ?? RecordingRepository(),
    sessions: _sessions,
  );

  @override
  void initState() {
    super.initState();
    _model.initialize();
  }

  @override
  void dispose() {
    _model.dispose();
    super.dispose();
  }

  Future<void> _startPractice(Topic topic, {PracticeSession? previous}) async {
    final savedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => PracticeScreen(topic: topic, goal: previous?.nextGoal),
      ),
    );
    if (savedPath == null) return;
    final video = File(savedPath);
    await _showReview(
      video,
      await _model.savePractice(video, topic, previous: previous),
    );
  }

  /// Opens the latest attempt, from which the others can be reached.
  Future<void> _openExercise(List<File> exercise) async {
    final video = exercise.first;
    // Without the stored review, saving would create a second one.
    if (await _model.loadSessions()) {
      await _showReview(video, _model.sessionFor(video));
    } else {
      _showMessage('Der Rückblick zu diesem Clip konnte nicht geladen werden.');
    }
  }

  Future<void> _showReview(File video, PracticeSession session) async {
    if (!mounted) return;
    final attempts = _model.attemptsWith((recording: video, session: session));
    final result = await Navigator.of(context).push<ReviewResult>(
      MaterialPageRoute(
        builder:
            (_) => SessionReviewScreen(
              attempts: attempts,
              initialIndex: attempts.indexWhere(
                (attempt) => attempt.session.id == session.id,
              ),
              sessions: _sessions,
              onDelete: (video) => _deleteClips([video]),
            ),
      ),
    );
    if (result == null) return;
    await _model.load();
    if (!result.tryAgain) {
      _showMessage('Rückblick gespeichert.');
    } else if (mounted) {
      final saved = result.session;
      await _startPractice(
        Topic(title: saved.topicTitle, category: saved.topicCategory),
        previous: saved,
      );
    }
  }

  /// Asks first and returns whether the clips are gone.
  Future<bool> _deleteClips(List<File> videos) async {
    final isSingle = videos.length == 1;
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: Text(
              isSingle
                  ? 'Clip löschen?'
                  : 'Alle ${videos.length} Versuche löschen?',
            ),
            content: Text(
              isSingle
                  ? 'Das Video und dein Rückblick dazu lassen sich nicht wiederherstellen.'
                  : 'Die Videos und deine Rückblicke dazu lassen sich nicht wiederherstellen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Abbrechen'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                style: TextButton.styleFrom(foregroundColor: AppColors.red),
                child: const Text('Löschen'),
              ),
            ],
          ),
    );
    if (shouldDelete != true) return false;
    final result = await _model.deleteClips(videos);
    switch (result) {
      case DeleteResult.deleted:
        break;
      case DeleteResult.reviewRemains:
        _showMessage(
          isSingle
              ? 'Der Clip wurde gelöscht, sein Rückblick aber nicht.'
              : 'Die Clips wurden gelöscht, aber nicht alle Rückblicke.',
        );
      case DeleteResult.failed:
        _showMessage(
          isSingle
              ? 'Der Clip konnte nicht gelöscht werden.'
              : 'Nicht alle Clips konnten gelöscht werden.',
        );
    }
    return result != DeleteResult.failed;
  }

  void _showAllRecordings() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => RecordingsScreen(
                viewModel: _model,
                onOpen: _openExercise,
                onDelete: _deleteClips,
              ),
        ),
      ),
    );
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Sprechraum')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: _model,
        builder:
            (context, _) => ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                Text(
                  _model.topic.title,
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      _model.topic.category,
                      style: const TextStyle(color: AppColors.muted),
                    ),
                    TextButton(
                      onPressed: _model.newTopic,
                      child: const Text('Anderes Thema'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () => _startPractice(_model.topic),
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                  child: const Text('1 Minute aufnehmen'),
                ),
                const SizedBox(height: 40),
                RecordingsSection(
                  viewModel: _model,
                  onOpen: _openExercise,
                  onDelete: _deleteClips,
                  onShowAll: _showAllRecordings,
                ),
              ],
            ),
      ),
    ),
  );
}
