import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';

/// Meditative 6-second breathing aura orb adapted from `index_story.html`
/// (40% sinusoidal inhale, 60% cosine exhale) using the exact warm orange/peach
/// gradient family subtly blended with the active chat color.
class BreathingAuraOrb extends StatefulWidget {
  final Color chatColor;
  final double size;
  final bool animate;

  const BreathingAuraOrb({
    super.key,
    required this.chatColor,
    this.size = 200,
    this.animate = true,
  });

  @override
  State<BreathingAuraOrb> createState() => _BreathingAuraOrbState();
}

class _BreathingAuraOrbState extends State<BreathingAuraOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 6000),
    );
    if (widget.animate) _controller.repeat();
  }

  @override
  void didUpdateWidget(covariant BreathingAuraOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!widget.animate && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  double _breathFactor(double cyclePos) {
    if (cyclePos < 0.4) {
      return math.sin((cyclePos / 0.4) * (math.pi / 2));
    }
    return 0.5 * (1 + math.cos(((cyclePos - 0.4) / 0.6) * math.pi));
  }

  @override
  Widget build(BuildContext context) {
    final core = Color.lerp(AppTheme.nowOrange, widget.chatColor, 0.18)!;
    final mid = Color.lerp(const Color(0xFFFF9A53), widget.chatColor, 0.14)!;
    final outer = Color.lerp(const Color(0xFFFFC89E), widget.chatColor, 0.10)!;
    final bg = AppTheme.systemBackground;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final f = widget.animate ? _breathFactor(_controller.value) : 0.45;
        final scaleX = 0.88 + f * 0.16;
        final scaleY = 0.86 + f * 0.18;

        return SizedBox(
          width: widget.size,
          height: widget.size,
          child: Center(
            child: Transform(
              alignment: Alignment.center,
              transform: Matrix4.diagonal3Values(scaleX, scaleY, 1.0),
              child: Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      core,
                      mid,
                      outer,
                      outer.withValues(alpha: AppTheme.isDark ? 0.25 : 0.18),
                      bg.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.34, 0.62, 0.80, 1.0],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Spotify-inspired floating mini-player pinned at the bottom of `Now` while
/// a focus block is running or awaiting keep-going.
class NowMiniPlayerBar extends StatelessWidget {
  final String trackTitle; // Bottleneck / session title
  final String artistName; // Chat name
  final Color chatColor;
  final String timeLabel;
  final bool isRunning;
  final VoidCallback onTap;

  const NowMiniPlayerBar({
    super.key,
    required this.trackTitle,
    required this.artistName,
    required this.chatColor,
    required this.timeLabel,
    required this.isRunning,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return GestureDetector(
      key: const Key('now_mini_player'),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
        decoration: BoxDecoration(
          color: AppTheme.secondarySystemBackground,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: AppTheme.cardBorderStrong,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: AppTheme.isDark ? 0.45 : 0.08),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            BreathingAuraOrb(
              chatColor: chatColor,
              size: 38,
              animate: isRunning,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trackTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.editorialItalic.copyWith(
                      fontSize: 18,
                      height: 1.05,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    artistName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.caption2.copyWith(
                      letterSpacing: 0.4,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              timeLabel,
              style: AppTheme.headline.copyWith(
                fontSize: 13.5,
                color: isRunning ? AppTheme.nowOrange : AppTheme.labelPrimary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 6),
            Icon(
              CupertinoIcons.chevron_up,
              size: 14,
              color: AppTheme.labelTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

/// Full Spotify-inspired "Now Playing" centerpiece shown inside `HabitChatScreen`
/// when `AppBrand.isNow` and a focus block is active.
class NowPlayingSessionHero extends StatelessWidget {
  final String trackTitle;
  final String artistName;
  final Color chatColor;
  final String timerText;
  final double progress; // 0..1 for countdown, null for stopwatch
  final bool isStopwatch;
  final bool awaitingKeepGoing;
  final VoidCallback? onStopOrFinish;
  final VoidCallback? onKeepGoing10;

  const NowPlayingSessionHero({
    super.key,
    required this.trackTitle,
    required this.artistName,
    required this.chatColor,
    required this.timerText,
    required this.progress,
    required this.isStopwatch,
    required this.awaitingKeepGoing,
    this.onStopOrFinish,
    this.onKeepGoing10,
  });

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Padding(
      key: const Key('now_playing_hero'),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            awaitingKeepGoing ? 'BLOCK COMPLETE' : 'NOW FOCUSING',
            style: AppTheme.eyebrow.copyWith(
              color: awaitingKeepGoing
                  ? AppTheme.nowOrange
                  : AppTheme.labelTertiary,
            ),
          ),
          const SizedBox(height: 20),
          BreathingAuraOrb(
            chatColor: chatColor,
            size: 196,
            animate: !awaitingKeepGoing,
          ),
          const SizedBox(height: 22),
          Text(
            trackTitle,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: AppTheme.editorialItalic.copyWith(fontSize: 28),
          ),
          const SizedBox(height: 4),
          Text(
            artistName,
            style: AppTheme.subheadline,
          ),
          const SizedBox(height: 22),
          if (!isStopwatch)
            ClipRRect(
              borderRadius: BorderRadius.circular(100),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                minHeight: 3,
                backgroundColor: AppTheme.tertiarySystemBackground,
                valueColor: AlwaysStoppedAnimation<Color>(AppTheme.nowOrange),
              ),
            ),
          const SizedBox(height: 12),
          Text(
            timerText,
            style: AppTheme.timerDisplay.copyWith(fontSize: 38),
          ),
          const SizedBox(height: 20),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (onKeepGoing10 != null) ...[
                OutlinedButton(
                  onPressed: onKeepGoing10,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.labelPrimary,
                    side: BorderSide(color: AppTheme.cardBorderStrong),
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 11,
                    ),
                  ),
                  child: Text('+10m', style: AppTheme.headline.copyWith(fontSize: 13.5)),
                ),
                const SizedBox(width: 12),
              ],
              if (onStopOrFinish != null)
                FilledButton(
                  onPressed: onStopOrFinish,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.nowOrange,
                    foregroundColor: AppTheme.nowCream,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 11,
                    ),
                  ),
                  child: Text(
                    awaitingKeepGoing ? 'Finish' : 'End block',
                    style: AppTheme.headline.copyWith(
                      fontSize: 13.5,
                      color: AppTheme.nowCream,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
