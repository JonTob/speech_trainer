import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../practice/practice_screen.dart';
import '../recordings/practice_session.dart';
import '../recordings/recording_repository.dart';
import '../recordings/session_repository.dart';
import '../recordings/session_review_screen.dart';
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

  Future<void> _startPractice() async {
    final topic = _model.topic;
    final savedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => PracticeScreen(topic: topic)),
    );
    if (savedPath == null) return;
    final video = File(savedPath);
    await _showReview(video, await _model.savePractice(video, topic));
  }

  Future<void> _openRecording(File video) async {
    // Without the stored review, saving would create a second one.
    if (await _model.loadSessions()) {
      await _showReview(video, _model.sessionFor(video));
    } else {
      _showMessage('Der Rückblick zu diesem Clip konnte nicht geladen werden.');
    }
  }

  Future<void> _showReview(File video, PracticeSession session) async {
    if (!mounted) return;
    final didSave = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder:
            (_) => SessionReviewScreen(
              recording: video,
              session: session,
              sessions: _sessions,
            ),
      ),
    );
    if (didSave != true) return;
    await _model.load();
    _showMessage('Rückblick gespeichert.');
  }

  Future<void> _deleteRecording(File video) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Clip löschen?'),
            content: const Text(
              'Das Video und dein Rückblick dazu lassen sich nicht wiederherstellen.',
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
    if (shouldDelete != true) return;
    switch (await _model.deleteRecording(video)) {
      case DeleteResult.deleted:
        break;
      case DeleteResult.reviewRemains:
        _showMessage('Der Clip wurde gelöscht, sein Rückblick aber nicht.');
      case DeleteResult.failed:
        _showMessage('Der Clip konnte nicht gelöscht werden.');
    }
  }

  void _showAllRecordings() {
    unawaited(
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder:
              (_) => RecordingsScreen(
                viewModel: _model,
                onOpen: _openRecording,
                onDelete: _deleteRecording,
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
                  onPressed: _startPractice,
                  style: FilledButton.styleFrom(backgroundColor: AppColors.red),
                  child: const Text('1 Minute aufnehmen'),
                ),
                const SizedBox(height: 40),
                RecordingsSection(
                  viewModel: _model,
                  onOpen: _openRecording,
                  onDelete: _deleteRecording,
                  onShowAll: _showAllRecordings,
                ),
              ],
            ),
      ),
    ),
  );
}
