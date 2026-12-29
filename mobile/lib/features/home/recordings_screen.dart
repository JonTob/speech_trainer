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
  final ValueChanged<List<File>> onOpen;
  final ValueChanged<List<File>> onDelete;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Alle Aufnahmen')),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) {
          final exercises = viewModel.exercises;
          if (exercises.isEmpty) {
            return const Center(child: Text('Noch keine Clips.'));
          }
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            itemCount: exercises.length,
            itemBuilder: (context, index) {
              final exercise = exercises[index];
              return RecordingTile(
                title: viewModel.titleFor(exercise.first),
                subtitle: viewModel.subtitleFor(exercise),
                onOpen: () => onOpen(exercise),
                onDelete: () => onDelete(exercise),
              );
            },
          );
        },
      ),
    ),
  );
}
