import 'dart:io';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../app_colors.dart';
import '../../log.dart';

/// Plays one clip. Needs a new key to switch to another one.
class ClipPlayer extends StatefulWidget {
  const ClipPlayer({required this.recording, super.key});

  final File recording;

  @override
  State<ClipPlayer> createState() => _ClipPlayerState();
}

class _ClipPlayerState extends State<ClipPlayer> {
  late final _controller = VideoPlayerController.file(widget.recording);
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await _controller.initialize();
    } catch (error, stackTrace) {
      logError('Opening the clip failed', error, stackTrace);
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) {
      return const Text(
        'Dieser Clip kann nicht geöffnet werden.',
        style: TextStyle(color: AppColors.red),
      );
    }
    return ValueListenableBuilder(
      valueListenable: _controller,
      builder:
          (context, video, _) => _Player(controller: _controller, video: video),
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
