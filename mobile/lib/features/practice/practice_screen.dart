import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../app_colors.dart';
import '../topics/topic.dart';
import 'practice_view_model.dart';

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({
    required this.topic,
    this.goal,
    this.viewModel,
    super.key,
  });

  final Topic topic;

  /// What to work on, taken from the previous attempt.
  final String? goal;
  final PracticeViewModel? viewModel;

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  late final _viewModel = widget.viewModel ?? PracticeViewModel();
  bool _isDialogOpen = false;

  @override
  void initState() {
    super.initState();
    _viewModel.addListener(_onViewModelChanged);
    _viewModel.initialize();
  }

  @override
  void dispose() {
    _viewModel.removeListener(_onViewModelChanged);
    _viewModel.dispose();
    super.dispose();
  }

  void _onViewModelChanged() {
    // The recording can end by itself while the dialog is open.
    if (_isDialogOpen && !_viewModel.isRecording) {
      _isDialogOpen = false;
      Navigator.of(context).pop();
    }
    if (_viewModel.phase == PracticePhase.finished) {
      Navigator.of(context).pop(_viewModel.savedPath);
    }
  }

  Future<void> _confirmEnding() async {
    _isDialogOpen = true;
    final end = await showDialog<VoidCallback>(
      context: context,
      useRootNavigator: false,
      builder:
          (context) => AlertDialog(
            title: const Text('Aufnahme beenden?'),
            content: const Text(
              'Ein verworfener Clip lässt sich nicht wiederherstellen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Weiter aufnehmen'),
              ),
              TextButton(
                onPressed:
                    () => Navigator.pop(context, _viewModel.discardRecording),
                style: TextButton.styleFrom(foregroundColor: AppColors.red),
                child: const Text('Verwerfen'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, _viewModel.stopAndSave),
                child: const Text('Speichern'),
              ),
            ],
          ),
    );
    _isDialogOpen = false;
    end?.call();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _viewModel,
    builder: (context, _) {
      final phase = _viewModel.phase;
      final isRecording = _viewModel.isRecording;
      final actionError = _viewModel.actionError;
      return PopScope<Object?>(
        canPop: switch (phase) {
          PracticePhase.recording ||
          PracticePhase.saving ||
          PracticePhase.discarding => false,
          _ => true,
        },
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && isRecording) _confirmEnding();
        },
        child: Scaffold(
          backgroundColor: AppColors.ink,
          appBar: AppBar(
            backgroundColor: AppColors.ink,
            foregroundColor: Colors.white,
          ),
          body: SafeArea(
            // Scrolls in landscape or with a large font.
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          widget.topic.title,
                          style: Theme.of(
                            context,
                          ).textTheme.titleLarge?.copyWith(color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          widget.goal == null
                              ? 'Sag deine Kernaussage, nenne ein Beispiel und schließe mit einem Fazit.'
                              : 'Dein Vorsatz: ${widget.goal}',
                          style: const TextStyle(color: AppColors.mutedOnDark),
                        ),
                        const SizedBox(height: 16),
                        Expanded(child: _CameraView(viewModel: _viewModel)),
                        const SizedBox(height: 16),
                        if (actionError != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              actionError,
                              style: const TextStyle(color: Colors.white),
                            ),
                          ),
                        if (isRecording) ...[
                          _Countdown(seconds: _viewModel.remainingSeconds),
                          const SizedBox(height: 12),
                        ],
                        FilledButton(
                          onPressed: switch (phase) {
                            PracticePhase.idle when _viewModel.cameraReady =>
                              _viewModel.startRecording,
                            PracticePhase.recording => _viewModel.stopAndSave,
                            _ => null,
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.red,
                            disabledBackgroundColor: Colors.white12,
                            disabledForegroundColor: AppColors.mutedOnDark,
                          ),
                          child: Text(switch (phase) {
                            PracticePhase.recording => 'Beenden und speichern',
                            PracticePhase.saving => 'Wird gespeichert …',
                            PracticePhase.discarding => 'Wird verworfen …',
                            _ => 'Aufnahme starten',
                          }),
                        ),
                        if (isRecording)
                          TextButton(
                            onPressed: _confirmEnding,
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Verwerfen'),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class _CameraView extends StatelessWidget {
  const _CameraView({required this.viewModel});

  final PracticeViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    if (viewModel.cameraReady) {
      return SizedBox(
        height: 200,
        child: Center(child: CameraPreview(viewModel.cameraController!)),
      );
    }
    final error = viewModel.cameraError;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          error ?? 'Kamera wird vorbereitet …',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white),
        ),
        if (error != null)
          TextButton(
            onPressed: viewModel.prepareCamera,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: const Text('Erneut versuchen'),
          ),
      ],
    );
  }
}

class _Countdown extends StatelessWidget {
  const _Countdown({required this.seconds});

  final ValueListenable<int> seconds;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: seconds,
    builder:
        (context, seconds, _) => Text(
          'Noch $seconds s',
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
  );
}
