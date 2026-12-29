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

  static const _visibleClips = 5;

  final HomeViewModel viewModel;
  final ValueChanged<File> onOpen;
  final ValueChanged<File> onDelete;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final videos = viewModel.videos;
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
        else if (videos.isEmpty)
          const Text(
            'Noch keine Clips. Sie werden nur auf diesem Gerät gespeichert.',
            style: TextStyle(color: AppColors.muted),
          ),
        for (final video in videos.take(_visibleClips))
          RecordingTile(
            title: viewModel.titleFor(video),
            subtitle: viewModel.subtitleFor(video),
            onOpen: () => onOpen(video),
            onDelete: () => onDelete(video),
          ),
        if (videos.length > _visibleClips)
          TextButton(
            onPressed: onShowAll,
            child: Text('Alle ${videos.length} anzeigen'),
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
