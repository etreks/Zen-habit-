import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/services/voice_note_service.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

/// Brutalist, minimalist inline voice message player shared by Bottleneck Notes
/// and Voice Deadlines.
class ZenVoiceNotePlayer extends StatelessWidget {
  final String path;
  final int durationSec;
  final VoidCallback? onDelete;
  final bool compact;

  const ZenVoiceNotePlayer({
    super.key,
    required this.path,
    required this.durationSec,
    this.onDelete,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<VoicePlaybackState>(
      valueListenable: VoiceNoteService.instance.playback,
      builder: (context, state, _) {
        final isMine = state.path == path;
        final isPlaying = isMine && state.isPlaying;
        final progress = isMine ? state.progress : 0.0;
        final totalSec = (isMine && state.durationMs > 0)
            ? (state.durationMs / 1000).round().clamp(1, 35999)
            : durationSec;
        final shownSec = isPlaying
            ? (state.positionMs / 1000).floor().clamp(0, totalSec)
            : totalSec;

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 10 : 12,
            vertical: compact ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: AppTheme.pillFill,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Row(
            children: [
              ValueListenableBuilder<String?>(
                valueListenable: VoiceNoteService.instance.loadingPath,
                builder: (context, loading, _) {
                  final isLoading = loading == path;
                  return ZenPressable(
                    pressedScale: 0.9,
                    onTap: () async {
                      HapticFeedback.selectionClick();
                      final ok = await VoiceNoteService.instance.togglePlay(path);
                      if (!ok && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Could not play voice message yet — wait a moment or check connection.'),
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    child: Container(
                      width: compact ? 30 : 34,
                      height: compact ? 30 : 34,
                      decoration: BoxDecoration(
                        color: AppTheme.labelPrimary,
                        shape: BoxShape.circle,
                      ),
                      child: isLoading
                          ? Padding(
                              padding: const EdgeInsets.all(8),
                              child: CircularProgressIndicator(
                                strokeWidth: 1.8,
                                color: AppTheme.systemBackground,
                              ),
                            )
                          : Icon(
                              isPlaying
                                  ? CupertinoIcons.pause_fill
                                  : CupertinoIcons.play_fill,
                              size: compact ? 13 : 14,
                              color: AppTheme.systemBackground,
                            ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              Expanded(
                child: LayoutBuilder(
                  builder: (ctx, constraints) {
                    final barW = constraints.maxWidth.clamp(40.0, 600.0);
                    return GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTapDown: (details) {
                        if (!isMine) {
                          unawaited(VoiceNoteService.instance.togglePlay(path));
                          return;
                        }
                        final frac =
                            (details.localPosition.dx / barW).clamp(0.0, 1.0);
                        unawaited(
                          VoiceNoteService.instance.seekToFraction(path, frac),
                        );
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(100),
                          child: Container(
                            height: 2.5,
                            color: AppTheme.quaternarySystemFill,
                            alignment: Alignment.centerLeft,
                            child: FractionallySizedBox(
                              widthFactor: progress > 0 ? progress : 0.0,
                              heightFactor: 1,
                              child: Container(
                                color: AppTheme.labelPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Text(
                VoiceNoteService.formatDuration(shownSec),
                style: AppTheme.caption1.copyWith(
                  fontSize: 12.5,
                  color: AppTheme.labelSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (onDelete != null) ...[
                const SizedBox(width: 6),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (isMine) {
                      unawaited(VoiceNoteService.instance.stopPlayback());
                    }
                    onDelete!();
                  },
                  child: Padding(
                    padding: const EdgeInsets.all(4),
                    child: Icon(
                      CupertinoIcons.xmark,
                      size: 13,
                      color: AppTheme.labelTertiary,
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Inline active voice recorder bar (live elapsed timer + Cancel + Done).
class ZenVoiceRecorderBar extends StatefulWidget {
  final VoidCallback onCancel;
  final Future<void> Function(VoiceRecordingResult result) onDone;

  const ZenVoiceRecorderBar({
    super.key,
    required this.onCancel,
    required this.onDone,
  });

  @override
  State<ZenVoiceRecorderBar> createState() => _ZenVoiceRecorderBarState();
}

class _ZenVoiceRecorderBarState extends State<ZenVoiceRecorderBar> {
  Timer? _timer;
  int _elapsedSec = 0;
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSec++);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _handleDone() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    _timer?.cancel();
    HapticFeedback.selectionClick();
    final res = await VoiceNoteService.instance.stopRecording();
    if (!mounted) return;
    if (res != null) {
      await widget.onDone(res);
    } else {
      widget.onCancel();
    }
  }

  Future<void> _handleCancel() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    _timer?.cancel();
    await VoiceNoteService.instance.cancelRecording();
    if (mounted) widget.onCancel();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.secondarySystemBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppTheme.systemRed.withValues(alpha: 0.45),
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: AppTheme.systemRed,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            VoiceNoteService.formatDuration(_elapsedSec),
            style: AppTheme.headline.copyWith(
              fontSize: 14.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          TextButton(
            onPressed: _stopping ? null : _handleCancel,
            style: TextButton.styleFrom(
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Cancel',
              style: AppTheme.caption1.copyWith(
                fontSize: 13.5,
                color: AppTheme.labelSecondary,
              ),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton(
            onPressed: _stopping ? null : _handleDone,
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.labelPrimary,
              foregroundColor: AppTheme.systemBackground,
              shape: const StadiumBorder(),
              minimumSize: Size.zero,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              'Done',
              style: AppTheme.headline.copyWith(
                fontSize: 13,
                color: AppTheme.systemBackground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
