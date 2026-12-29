import 'dart:io';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../recordings/recording_tile.dart';
import 'home_view_model.dart';

class RecordingsSection extends StatelessWidget {
  const RecordingsSection({
    required this.viewModel,
    required this.onOpen,
    required this.onDelete,
    required this.onShowAll,
    super.key,
  });

  static const _visibleExercises = 5;

  final HomeViewModel viewModel;
  final ValueChanged<List<File>> onOpen;
  final ValueChanged<List<File>> onDelete;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final exercises = viewModel.exercises;
    final loadError = viewModel.loadError;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Aufnahmen', style: Theme.of(context).textTheme.titleLarge),
        if (viewModel.practiceCount > 0)
          Text(_progress, style: const TextStyle(color: AppColors.muted)),
        const SizedBox(height: 8),
        if (loadError != null)
          Text(loadError, style: const TextStyle(color: AppColors.red))
        else if (exercises.isEmpty)
          const Text(
            'Noch keine Clips. Sie werden nur auf diesem Gerät gespeichert.',
            style: TextStyle(color: AppColors.muted),
          ),
        for (final exercise in exercises.take(_visibleExercises))
          RecordingTile(
            title: viewModel.titleFor(exercise.first),
            subtitle: viewModel.subtitleFor(exercise),
            onOpen: () => onOpen(exercise),
            onDelete: () => onDelete(exercise),
          ),
        if (exercises.length > _visibleExercises)
          TextButton(
            onPressed: onShowAll,
            child: Text('Alle ${exercises.length} anzeigen'),
          ),
      ],
    );
  }

  String get _progress {
    final count = viewModel.practiceCount;
    final streak = viewModel.currentStreak;
    return [
      count == 1 ? '1 Übung' : '$count Übungen',
      if (streak > 1) '$streak Tage in Folge',
    ].join(', ');
  }
}
