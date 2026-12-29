import 'package:flutter/material.dart';

import '../../app_colors.dart';

class RecordingTile extends StatelessWidget {
  const RecordingTile({
    required this.title,
    required this.subtitle,
    required this.onOpen,
    required this.onDelete,
    super.key,
  });

  final String title;
  final String subtitle;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => ListTile(
    onTap: onOpen,
    contentPadding: EdgeInsets.zero,
    shape: const Border(bottom: BorderSide(color: AppColors.line)),
    title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
    subtitle: Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis),
    trailing: IconButton(
      tooltip: 'Clip löschen',
      onPressed: onDelete,
      icon: const Icon(Icons.delete_outline),
    ),
  );
}
