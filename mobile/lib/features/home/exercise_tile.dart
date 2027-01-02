import 'dart:io';

import 'package:flutter/material.dart';

import '../../app_colors.dart';
import 'home_view_model.dart';

/// One exercise with all its attempts, newest first.
class ExerciseTile extends StatelessWidget {
  const ExerciseTile({
    required this.viewModel,
    required this.exercise,
    required this.onOpen,
    required this.onDelete,
    super.key,
  });

  final HomeViewModel viewModel;
  final List<File> exercise;
  final ValueChanged<List<File>> onOpen;
  final ValueChanged<List<File>> onDelete;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: () => onOpen(exercise),
    contentPadding: EdgeInsets.zero,
    shape: const Border(bottom: BorderSide(color: AppColors.line)),
    title: Text(
      viewModel.titleFor(exercise),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    subtitle: Text(
      viewModel.subtitleFor(exercise),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
    trailing: IconButton(
      tooltip: 'Löschen',
      onPressed: () => onDelete(exercise),
      icon: const Icon(Icons.delete_outline),
    ),
  );
}
