import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../app_colors.dart';
import '../../log.dart';
import 'practice_session.dart';
import 'session_repository.dart';

class SessionReviewScreen extends StatefulWidget {
  const SessionReviewScreen({
    required this.recording,
    required this.session,
    required this.sessions,
    super.key,
  });

  final File recording;
  final PracticeSession session;
  final SessionRepository sessions;

  @override
  State<SessionReviewScreen> createState() => _SessionReviewScreenState();
}

class _SessionReviewScreenState extends State<SessionReviewScreen> {
  static const _focusOptions = [
    'Klare Struktur',
    'Sprechtempo',
    'Blickkontakt',
    'Stimme & Pausen',
    'Beispiele',
  ];

  late final _player = VideoPlayerController.file(widget.recording);
  late final _wentWell = TextEditingController(text: widget.session.wentWell);
  late final _nextTime = TextEditingController(text: widget.session.nextTime);
  late String _focus = widget.session.focus;
  bool _playerFailed = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _loadVideo();
  }

  Future<void> _loadVideo() async {
    try {
      await _player.initialize();
    } catch (error, stackTrace) {
      logError('Opening the clip failed', error, stackTrace);
      if (mounted) setState(() => _playerFailed = true);
    }
  }

  @override
  void dispose() {
    _player.dispose();
    _wentWell.dispose();
    _nextTime.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _isSaving = true);
    try {
      await widget.sessions.save(
        widget.session.withReview(
          focus: _focus,
          wentWell: _wentWell.text.trim(),
          nextTime: _nextTime.text.trim(),
        ),
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (error, stackTrace) {
      logError('Saving the review failed', error, stackTrace);
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Der Rückblick konnte nicht gespeichert werden.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Rückblick')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(widget.session.topicTitle, style: textTheme.titleLarge),
            const SizedBox(height: 16),
            if (_playerFailed)
              const Text(
                'Dieser Clip kann nicht geöffnet werden.',
                style: TextStyle(color: AppColors.red),
              )
            else
              ValueListenableBuilder(
                valueListenable: _player,
                builder:
                    (context, video, _) =>
                        _Player(controller: _player, video: video),
              ),
            const SizedBox(height: 24),
            Text('Worauf achtest du?', style: textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                for (final option in _focusOptions)
                  ChoiceChip(
                    label: Text(option),
                    selected: _focus == option,
                    onSelected: (_) => setState(() => _focus = option),
                  ),
              ],
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _wentWell,
              maxLength: 240,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Was lief gut?'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _nextTime,
              maxLength: 240,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Was machst du nächstes Mal anders?',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _isSaving ? null : _save,
              child: const Text('Rückblick speichern'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Player extends StatelessWidget {
  const _Player({required this.controller, required this.video});

  final VideoPlayerController controller;
  final VideoPlayerValue video;

  @override
  Widget build(BuildContext context) {
    if (!video.isInitialized) {
      return const AspectRatio(
        aspectRatio: 16 / 9,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return Column(
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height / 2,
          ),
          child: AspectRatio(
            aspectRatio: video.aspectRatio,
            child: VideoPlayer(controller),
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: video.isPlaying ? 'Pause' : 'Abspielen',
              onPressed: video.isPlaying ? controller.pause : controller.play,
              icon: Icon(video.isPlaying ? Icons.pause : Icons.play_arrow),
            ),
            Expanded(
              child: VideoProgressIndicator(
                controller,
                allowScrubbing: true,
                padding: const EdgeInsets.symmetric(vertical: 16),
                colors: const VideoProgressColors(
                  playedColor: AppColors.ink,
                  bufferedColor: AppColors.line,
                  backgroundColor: AppColors.line,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Text(_format(video.duration)),
          ],
        ),
      ],
    );
  }

  static String _format(Duration duration) {
    final seconds = duration.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '${duration.inMinutes}:$seconds';
  }
}
