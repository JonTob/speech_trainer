import 'dart:io';

import 'package:flutter/material.dart';

import '../../log.dart';
import 'clip_player.dart';
import 'practice_session.dart';
import 'session_repository.dart';

/// What the page returns after saving.
typedef ReviewResult = ({PracticeSession session, bool tryAgain});

class SessionReviewScreen extends StatefulWidget {
  const SessionReviewScreen({
    required this.attempts,
    required this.sessions,
    required this.onDelete,
    this.initialIndex = 0,
    super.key,
  });

  /// All attempts at the topic, oldest first.
  final List<Attempt> attempts;
  final int initialIndex;
  final SessionRepository sessions;

  /// Returns whether the clip is gone.
  final Future<bool> Function(File recording) onDelete;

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

  late final _attempts = [...widget.attempts];
  late int _index = widget.initialIndex;
  late final _wentWell = TextEditingController(text: _review.wentWell);
  late final _nextTime = TextEditingController(text: _review.nextTime);
  late String _focus = _review.focus;
  bool _isBusy = false;

  PracticeSession get _review => _attempts[_index].session;

  @override
  void dispose() {
    _wentWell.dispose();
    _nextTime.dispose();
    super.dispose();
  }

  /// Keeps what was typed for the current attempt.
  void _keepInput() {
    _attempts[_index] = (
      recording: _attempts[_index].recording,
      session: _review.withReview(
        focus: _focus,
        wentWell: _wentWell.text.trim(),
        nextTime: _nextTime.text.trim(),
      ),
    );
  }

  void _show(int index) => setState(() {
    _index = index;
    _wentWell.text = _review.wentWell;
    _nextTime.text = _review.nextTime;
    _focus = _review.focus;
  });

  Future<void> _delete() async {
    setState(() => _isBusy = true);
    final isGone = await widget.onDelete(_attempts[_index].recording);
    if (!mounted) return;
    setState(() => _isBusy = false);
    if (!isGone) return;
    _attempts.removeAt(_index);
    _show(_index == 0 ? 0 : _index - 1);
  }

  Future<void> _save({required bool tryAgain}) async {
    setState(() => _isBusy = true);
    try {
      _keepInput();
      for (final attempt in _attempts) {
        await widget.sessions.save(attempt.session);
      }
      if (!mounted) return;
      Navigator.of(
        context,
      ).pop<ReviewResult>((session: _review, tryAgain: tryAgain));
    } catch (error, stackTrace) {
      logError('Saving the review failed', error, stackTrace);
      if (!mounted) return;
      setState(() => _isBusy = false);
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
    final goal = _review.goal;
    final recording = _attempts[_index].recording;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rückblick'),
        actions: [
          if (_attempts.length > 1)
            IconButton(
              tooltip: 'Diesen Versuch löschen',
              onPressed: _isBusy ? null : _delete,
              icon: const Icon(Icons.delete_outline),
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            Text(_review.topicTitle, style: textTheme.titleLarge),
            if (goal != null) ...[
              const SizedBox(height: 4),
              Text('Dein Vorsatz: $goal'),
            ],
            const SizedBox(height: 16),
            if (_attempts.length > 1) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (var index = 0; index < _attempts.length; index++)
                    ChoiceChip(
                      label: Text('${index + 1}. Versuch'),
                      selected: index == _index,
                      onSelected:
                          _isBusy
                              ? null
                              : (_) {
                                _keepInput();
                                _show(index);
                              },
                    ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            ClipPlayer(key: ValueKey(recording.path), recording: recording),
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
            _NoteField(controller: _wentWell, label: 'Was lief gut?'),
            const SizedBox(height: 8),
            _NoteField(
              controller: _nextTime,
              label: 'Was machst du nächstes Mal anders?',
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _isBusy ? null : () => _save(tryAgain: false),
              child: const Text('Rückblick speichern'),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _isBusy ? null : () => _save(tryAgain: true),
              child: const Text('Speichern und neuen Versuch aufnehmen'),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoteField extends StatelessWidget {
  const _NoteField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    maxLength: 240,
    maxLines: 2,
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(labelText: label),
  );
}
