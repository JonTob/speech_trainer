import 'dart:io';

import 'package:flutter/material.dart';

import '../recordings/recording_tile.dart';
import 'home_view_model.dart';

class RecordingsScreen extends StatelessWidget {
  const RecordingsScreen({
    required this.viewModel,
    required this.onOpen,
    required this.onDelete,
    super.key,
  });

  final HomeViewModel viewModel;
  final ValueChanged<File> onOpen;
  final ValueChanged<File> onDelete;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alle Aufnahmen')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final videos = viewModel.videos;
          if (videos.isEmpty) {
            return const Center(child: Text('Noch keine Clips.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: videos.length,
            itemBuilder: (context, index) {
              final video = videos[index];
              return RecordingTile(
                title: viewModel.titleFor(video),
                subtitle: viewModel.subtitleFor(video),
                onOpen: () => onOpen(video),
                onDelete: () => onDelete(video),
              );
            },
          );
        },
      ),
    ),
  );
}
