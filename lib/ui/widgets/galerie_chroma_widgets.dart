import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

/// Soft-white (`#F4F4F5`) or solid-ink (`#09090B`) stadium pill button in
/// `TgnSoftRound` font matching Version 5 (Galerie Chroma).
class ChromaPillButton extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final bool solid;
  final bool danger;
  final bool iconOnly;
  final Color? backgroundColor;
  final EdgeInsetsGeometry? padding;
  final double? minHeight;

  const ChromaPillButton({
    super.key,
    required this.child,
    this.onTap,
    this.solid = false,
    this.danger = false,
    this.iconOnly = false,
    this.backgroundColor,
    this.padding,
    this.minHeight,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ??
        (solid
            ? AppTheme.labelPrimary
            : (danger
                ? AppTheme.chromaDanger.withValues(alpha: 0.10)
                : AppTheme.pillFill));
    final fg = solid
        ? AppTheme.systemBackground
        : (danger ? AppTheme.chromaDanger : AppTheme.labelPrimary);

    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.97,
      child: Container(
        constraints: BoxConstraints(
          minWidth: iconOnly ? 38 : 0,
          minHeight: minHeight ?? (iconOnly ? 36 : 34),
        ),
        padding: padding ??
            (iconOnly
                ? const EdgeInsets.symmetric(horizontal: 10)
                : const EdgeInsets.symmetric(horizontal: 15, vertical: 8)),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
        ),
        alignment: Alignment.center,
        child: DefaultTextStyle.merge(
          style: AppTheme.buttonText.copyWith(color: fg),
          child: IconTheme.merge(
            data: IconThemeData(color: fg, size: 17),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Custom 3-line Settings sliders icon matching `05-galerie-chroma`.
class ChromaSlidersIcon extends StatelessWidget {
  final Color color;
  final Color fillColor;
  final double size;

  const ChromaSlidersIcon({
    super.key,
    this.color = const Color(0xFF09090B),
    this.fillColor = const Color(0xFFF4F4F5),
    this.size = 18,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SlidersPainter(color: color, fillColor: fillColor),
    );
  }
}

class _SlidersPainter extends CustomPainter {
  final Color color;
  final Color fillColor;

  _SlidersPainter({required this.color, required this.fillColor});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 18.0;
    final linePaint = Paint()
      ..color = color
      ..strokeWidth = 1.45 * s
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final knobFill = Paint()
      ..color = fillColor
      ..style = PaintingStyle.fill;

    void row(double y, double cx) {
      canvas.drawLine(Offset(2.5 * s, y * s), Offset(15.5 * s, y * s), linePaint);
      canvas.drawCircle(Offset(cx * s, y * s), 1.65 * s, knobFill);
      canvas.drawCircle(Offset(cx * s, y * s), 1.65 * s, linePaint);
    }

    row(4.5, 6.2);
    row(9.0, 11.8);
    row(13.5, 7.4);
  }

  @override
  bool shouldRepaint(covariant _SlidersPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.fillColor != fillColor;
}

/// Custom 3-bar Stats icon matching `05-galerie-chroma`.
class ChromaStatsBarsIcon extends StatelessWidget {
  final Color color;
  final double size;

  const ChromaStatsBarsIcon({
    super.key,
    this.color = const Color(0xFF09090B),
    this.size = 16,
  });

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StatsBarsPainter(color: color),
    );
  }
}

class _StatsBarsPainter extends CustomPainter {
  final Color color;
  _StatsBarsPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 16.0;
    final p = Paint()
      ..color = color
      ..strokeWidth = 1.55 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(3 * s, 13 * s), Offset(3 * s, 8 * s), p);
    canvas.drawLine(Offset(8 * s, 13 * s), Offset(8 * s, 3 * s), p);
    canvas.drawLine(Offset(13 * s, 13 * s), Offset(13 * s, 6 * s), p);
  }

  @override
  bool shouldRepaint(covariant _StatsBarsPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Format ISO `YYYY-MM-DD` to compact mobile back-face format: `1 JAN`.
String formatCompactDayMonth(String dueDateKey) {
  try {
    final dt = HabitDateUtils.parseLocalDateKey(dueDateKey);
    const months = [
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    return '${dt.day} ${months[dt.month - 1]}';
  } catch (_) {
    return dueDateKey.toUpperCase();
  }
}

/// Interactive 3D Dylan Blaty Deadline Card Stack for Version 5 (Galerie Chroma).
/// - Manages deck index & flip state LOCALLY so scrolling/swiping cards never
///   rebuilds or janks the chat list below.
/// - Swipe Right: marks completed -> smoothly drains color to neutral gray `#E4E4E7` in place.
/// - Swipe Left: moves to "Not completed" (or Undoes completion if already gray).
/// - Tap: 3D Y-flip to pure Black & White back with `1 JAN` compact date + `Complete`/`Undo` + `Open`.
/// - Vertical flick/drag: cycles stack cards cleanly with weighted feel.
class ChromaDeadlineDeck extends StatefulWidget {
  final List<UpcomingMilestoneEntry> entries;
  final bool tall;
  final Duration? autoCycleInterval;
  final Future<void> Function(UpcomingMilestoneEntry entry, bool completed)?
      onToggleComplete;
  final Future<void> Function(UpcomingMilestoneEntry entry)? onMarkNotCompleted;
  final Future<void> Function(UpcomingMilestoneEntry entry)? onOpen;
  final Future<void> Function(UpcomingMilestoneEntry entry)? onReschedule;
  final VoidCallback? onTapEmpty;

  const ChromaDeadlineDeck({
    super.key,
    required this.entries,
    this.tall = false,
    this.autoCycleInterval,
    this.onToggleComplete,
    this.onMarkNotCompleted,
    this.onOpen,
    this.onReschedule,
    this.onTapEmpty,
  });

  @override
  State<ChromaDeadlineDeck> createState() => _ChromaDeadlineDeckState();
}

class _ChromaDeadlineDeckState extends State<ChromaDeadlineDeck> {
  int _deckIndex = 0;
  String? _flippedMilestoneId;
  double _dragDx = 0;
  double _dragDy = 0;
  bool _dragging = false;
  bool _horizontalLock = false;
  bool _verticalLock = false;
  Timer? _autoTimer;

  @override
  void initState() {
    super.initState();
    _setupAutoTimer();
  }

  @override
  void didUpdateWidget(covariant ChromaDeadlineDeck oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.entries.isEmpty) {
      _deckIndex = 0;
      _flippedMilestoneId = null;
    } else if (_deckIndex >= widget.entries.length) {
      _deckIndex = 0;
    }
    if (oldWidget.autoCycleInterval != widget.autoCycleInterval) {
      _setupAutoTimer();
    }
  }

  void _setupAutoTimer() {
    _autoTimer?.cancel();
    final interval = widget.autoCycleInterval;
    if (interval == null) return;
    _autoTimer = Timer.periodic(interval, (_) {
      if (!mounted || widget.entries.length <= 1 || _dragging) return;
      setState(() {
        _flippedMilestoneId = null;
        _deckIndex = (_deckIndex + 1) % widget.entries.length;
      });
    });
  }

  @override
  void dispose() {
    _autoTimer?.cancel();
    super.dispose();
  }

  void _cycle(int delta) {
    if (widget.entries.length <= 1) return;
    HapticFeedback.selectionClick();
    final n = widget.entries.length;
    setState(() {
      _flippedMilestoneId = null;
      _deckIndex = (_deckIndex + delta + n) % n;
    });
  }

  Future<void> _handleHorizontalRelease(UpcomingMilestoneEntry front) async {
    final dx = _dragDx;
    setState(() {
      _dragDx = 0;
      _dragDy = 0;
      _dragging = false;
      _horizontalLock = false;
      _verticalLock = false;
    });
    if (dx > 72) {
      // Swipe right -> complete (turn neutral gray in place)
      HapticFeedback.mediumImpact();
      if (!front.milestone.isCompleted && widget.onToggleComplete != null) {
        await widget.onToggleComplete!(front, true);
      }
    } else if (dx < -72) {
      // Swipe left -> if already completed (gray), undo back to color; else Not completed!
      HapticFeedback.mediumImpact();
      if (front.milestone.isCompleted) {
        if (widget.onToggleComplete != null) {
          await widget.onToggleComplete!(front, false);
        }
      } else if (widget.onMarkNotCompleted != null) {
        await widget.onMarkNotCompleted!(front);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.entries;
    if (list.isEmpty) {
      return GestureDetector(
        onTap: widget.onTapEmpty,
        child: Container(
          height: widget.tall ? 220 : 124,
          decoration: BoxDecoration(
            color: AppTheme.pillFill,
            borderRadius: BorderRadius.circular(2),
          ),
          alignment: Alignment.center,
          child: Text(
            'NOTHING DUE TODAY',
            style: AppTheme.kicker.copyWith(
              color: AppTheme.labelSecondary.withValues(alpha: 0.72),
            ),
          ),
        ),
      );
    }

    final n = list.length;
    final frontIdx = ((_deckIndex % n) + n) % n;
    final showN = widget.tall ? math.min(n, 5) : math.min(n, 4);
    final cardH = widget.tall ? 192.0 : 158.0;
    final stepY = widget.tall ? 48.0 : 18.0;
    final stageH = cardH + (math.max(0, showN - 1) * stepY) + 12.0;

    // Paint back-to-front so offset 0 is always top-most in the Stack!
    final visibleOffsets = <int>[
      for (int off = showN - 1; off >= 0; off--) off,
    ];

    return SizedBox(
      height: stageH,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final offset in visibleOffsets)
            _buildCardSlot(
              entry: list[(frontIdx + offset) % n],
              offset: offset,
              cardH: cardH,
              stepY: stepY,
              isFront: offset == 0,
            ),
        ],
      ),
    );
  }

  Widget _buildCardSlot({
    required UpcomingMilestoneEntry entry,
    required int offset,
    required double cardH,
    required double stepY,
    required bool isFront,
  }) {
    final isFlipped =
        isFront && _flippedMilestoneId == entry.milestone.id && !_dragging;
    final baseY = offset * stepY;
    final baseScale = 1.0 - (offset * 0.048);
    final baseOpacity = math.max(0.45, 1.0 - (offset * 0.14));

    final dx = isFront && _dragging && _horizontalLock ? _dragDx : 0.0;
    final dy = isFront && _dragging && _verticalLock ? _dragDy * 0.42 : 0.0;
    final rotZ = isFront && _dragging && _horizontalLock
        ? (_dragDx / 900.0).clamp(-0.08, 0.08)
        : 0.0;

    final swipeProgress = isFront && _dragging && _horizontalLock
        ? (_dragDx.abs() / 110.0).clamp(0.0, 1.0)
        : 0.0;
    final swipeLabel = _dragDx >= 0
        ? (entry.milestone.isCompleted ? 'COMPLETED' : 'COMPLETE')
        : (entry.milestone.isCompleted ? 'UNDO' : 'NOT COMPLETED');

    final cardWidget = AnimatedContainer(
      duration: _dragging
          ? Duration.zero
          : const Duration(milliseconds: 480),
      curve: Curves.easeOutCubic,
      transformAlignment: Alignment.topCenter,
      transform: Matrix4.identity()
        ..translate(dx, baseY + dy)
        ..rotateZ(rotZ)
        ..scale(isFlipped ? baseScale * 1.03 : baseScale),
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 360),
        opacity: baseOpacity,
        child: SizedBox(
          height: cardH,
          width: double.infinity,
          child: _FlippableDeadlinePlate(
            entry: entry,
            isFlipped: isFlipped,
            swipeVeilOpacity: swipeProgress,
            swipeVeilLabel: swipeLabel,
            onToggleComplete: widget.onToggleComplete == null
                ? null
                : () async {
                    await widget.onToggleComplete!(
                      entry,
                      !entry.milestone.isCompleted,
                    );
                    if (mounted) setState(() => _flippedMilestoneId = null);
                  },
            onOpen: widget.onOpen == null
                ? null
                : () async {
                    setState(() => _flippedMilestoneId = null);
                    await widget.onOpen!(entry);
                  },
            onReschedule: widget.onReschedule == null
                ? null
                : () async {
                    await widget.onReschedule!(entry);
                  },
          ),
        ),
      ),
    );

    if (!isFront) {
      return Positioned(
        left: 0,
        right: 0,
        top: 0,
        child: GestureDetector(
          onTap: () => _cycle(offset),
          child: cardWidget,
        ),
      );
    }

    return Positioned(
      left: 0,
      right: 0,
      top: 0,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() {
            _flippedMilestoneId = _flippedMilestoneId == entry.milestone.id
                ? null
                : entry.milestone.id;
          });
        },
        onPanStart: (_) {
          if (widget.autoCycleInterval != null) return;
          setState(() {
            _dragging = true;
            _dragDx = 0;
            _dragDy = 0;
            _horizontalLock = false;
            _verticalLock = false;
          });
        },
        onPanUpdate: (details) {
          if (widget.autoCycleInterval != null) return;
          setState(() {
            _dragDx += details.delta.dx;
            _dragDy += details.delta.dy;
            if (!_horizontalLock && !_verticalLock) {
              if (_dragDx.abs() > 10 && _dragDx.abs() >= _dragDy.abs()) {
                _horizontalLock = true;
              } else if (_dragDy.abs() > 10) {
                _verticalLock = true;
              }
            }
          });
        },
        onPanEnd: (details) {
          if (widget.autoCycleInterval != null) return;
          if (_horizontalLock) {
            unawaited(_handleHorizontalRelease(entry));
          } else if (_verticalLock) {
            final vy = details.velocity.pixelsPerSecond.dy;
            final dy = _dragDy;
            setState(() {
              _dragDx = 0;
              _dragDy = 0;
              _dragging = false;
              _horizontalLock = false;
              _verticalLock = false;
            });
            if (dy < -28 || vy < -260) {
              _cycle(1);
            } else if (dy > 28 || vy > 260) {
              _cycle(-1);
            }
          } else {
            setState(() {
              _dragDx = 0;
              _dragDy = 0;
              _dragging = false;
              _horizontalLock = false;
              _verticalLock = false;
            });
          }
        },
        onPanCancel: () {
          setState(() {
            _dragDx = 0;
            _dragDy = 0;
            _dragging = false;
            _horizontalLock = false;
            _verticalLock = false;
          });
        },
        child: cardWidget,
      ),
    );
  }
}

class _FlippableDeadlinePlate extends StatelessWidget {
  final UpcomingMilestoneEntry entry;
  final bool isFlipped;
  final double swipeVeilOpacity;
  final String swipeVeilLabel;
  final VoidCallback? onToggleComplete;
  final VoidCallback? onOpen;
  final VoidCallback? onReschedule;

  const _FlippableDeadlinePlate({
    required this.entry,
    required this.isFlipped,
    required this.swipeVeilOpacity,
    required this.swipeVeilLabel,
    this.onToggleComplete,
    this.onOpen,
    this.onReschedule,
  });

  String _dueKicker() {
    if (entry.milestone.isCompleted) return '✓ COMPLETED';
    final d = entry.daysUntilDue;
    if (d < 0) return 'OVERDUE ${d.abs()}D';
    if (d == 0) return 'TODAY';
    if (d == 1) return 'TOMORROW';
    return formatCompactDayMonth(entry.milestone.dueDateKey);
  }

  @override
  Widget build(BuildContext context) {
    final isDone = entry.milestone.isCompleted;
    final parentCol = GoogleCalendarColors.byId(entry.habit.calendarColorId);
    final faceBg = isDone ? AppTheme.doneCardBg : parentCol.color;
    final faceInk = isDone ? AppTheme.doneCardInk : parentCol.ink;
    final headline = entry.milestone.note.trim().isNotEmpty ||
            entry.milestone.hasAudio
        ? entry.milestone.displayLabel
        : entry.bottleneck.title;

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: isFlipped ? math.pi : 0.0),
      duration: const Duration(milliseconds: 520),
      curve: Curves.easeInOutCubic,
      builder: (context, angle, _) {
        final showBack = angle > (math.pi / 2);
        final transform = Matrix4.identity()
          ..setEntry(3, 2, 0.001)
          ..rotateY(angle);

        return Transform(
          alignment: Alignment.center,
          transform: transform,
          child: showBack
              ? Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.rotationY(math.pi),
                  child: _buildBackFace(headline, isDone),
                )
              : _buildFrontFace(faceBg, faceInk, headline, isDone),
        );
      },
    );
  }

  Widget _buildFrontFace(
    Color faceBg,
    Color faceInk,
    String headline,
    bool isDone,
  ) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: faceBg,
        borderRadius: BorderRadius.circular(2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDone ? 0.07 : 0.16),
            blurRadius: isDone ? 24 : 38,
            offset: const Offset(0, 14),
            spreadRadius: -8,
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Top row: Chat name left | Bottleneck title right
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.habit.name.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.kicker.copyWith(
                          fontSize: 10,
                          color: faceInk.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        entry.bottleneck.title.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.right,
                        style: AppTheme.kicker.copyWith(
                          fontSize: 10,
                          color: faceInk.withValues(alpha: 0.72),
                        ),
                      ),
                    ),
                  ],
                ),
                // Headline + bottom-left TODAY / ✓ Completed kicker
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      headline,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.title2.copyWith(
                        fontSize: 20.5,
                        height: 1.18,
                        color: faceInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _dueKicker(),
                      style: AppTheme.kicker.copyWith(
                        fontSize: 10,
                        color: faceInk.withValues(alpha: 0.68),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (swipeVeilOpacity > 0.04)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black.withValues(alpha: 0.34 * swipeVeilOpacity),
                child: Center(
                  child: Opacity(
                    opacity: swipeVeilOpacity,
                    child: Text(
                      swipeVeilLabel,
                      style: AppTheme.kicker.copyWith(
                        fontSize: 12,
                        letterSpacing: 1.8,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildBackFace(String headline, bool isDone) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.backCardBg,
        borderRadius: BorderRadius.circular(2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.24),
            blurRadius: 42,
            offset: const Offset(0, 16),
            spreadRadius: -8,
          ),
        ],
      ),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      entry.habit.name.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.kicker.copyWith(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: onReschedule,
                    child: Text(
                      formatCompactDayMonth(entry.milestone.dueDateKey),
                      style: AppTheme.kicker.copyWith(
                        fontSize: 10,
                        color: Colors.white.withValues(alpha: 0.68),
                        decoration: TextDecoration.underline,
                        decorationColor: Colors.white.withValues(alpha: 0.45),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                headline,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.title2.copyWith(
                  fontSize: 19,
                  height: 1.18,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          Row(
            children: [
              ZenPressable(
                onTap: onToggleComplete,
                pressedScale: 0.96,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    isDone ? 'Undo' : 'Complete',
                    style: AppTheme.buttonText.copyWith(
                      fontSize: 12.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              ZenPressable(
                onTap: onOpen,
                pressedScale: 0.96,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    'Open',
                    style: AppTheme.buttonText.copyWith(
                      fontSize: 12.5,
                      color: const Color(0xFF09090B),
                    ),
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

/// Pinned Floating Frosted Capsule Bar (Idle) & Original Zen Bottom Time-Measure Dock (Running).
/// Shared identically by Home Screen and Chat Tracker tab!
class ChromaFloatingBottomDock extends StatelessWidget {
  final String bottleneckLabel;
  final Color chatColor;
  final int selectedMinutes; // 0 = Stopwatch
  final List<int> durationOptions; // default [10, 20, 30, 40, 0]
  final bool showPlusButton;
  final VoidCallback onPickBottleneck;
  final VoidCallback onStart;
  final ValueChanged<int> onSelectDuration;
  final VoidCallback? onAddChat;

  // Running timer state (when non-null, transforms into Original Zen bottom dock)
  final bool isRunning;
  final bool isStopwatch;
  final bool isAwaitingKeepGoing;
  final String runningLabel;
  final String runningClockText;
  final double progressFraction;
  final VoidCallback? onTapRunning;
  final VoidCallback? onPlus10;
  final VoidCallback? onFinish;

  const ChromaFloatingBottomDock({
    super.key,
    required this.bottleneckLabel,
    required this.chatColor,
    required this.selectedMinutes,
    this.durationOptions = const [10, 20, 30, 40, 0],
    this.showPlusButton = false,
    required this.onPickBottleneck,
    required this.onStart,
    required this.onSelectDuration,
    this.onAddChat,
    this.isRunning = false,
    this.isStopwatch = false,
    this.isAwaitingKeepGoing = false,
    this.runningLabel = '',
    this.runningClockText = '00:00',
    this.progressFraction = 0.0,
    this.onTapRunning,
    this.onPlus10,
    this.onFinish,
  });

  @override
  Widget build(BuildContext context) {
    final playInk = GoogleCalendarColors.inkFor(chatColor);

    if (isRunning) {
      final dotColor = isStopwatch ? AppTheme.chromaGreen : chatColor;
      return SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0x1409090B),
                    width: 0.8,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.14),
                      blurRadius: 42,
                      offset: const Offset(0, 14),
                      spreadRadius: -10,
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!isStopwatch)
                      SizedBox(
                        height: 2.5,
                        width: double.infinity,
                        child: LinearProgressIndicator(
                          value: progressFraction.clamp(0.0, 1.0),
                          backgroundColor: const Color(0x1209090B),
                          valueColor: AlwaysStoppedAnimation<Color>(chatColor),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 15, 14, 16),
                      child: Row(
                        children: [
                          Expanded(
                            child: GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: onTapRunning,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: dotColor,
                                          borderRadius:
                                              BorderRadius.circular(1),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          isAwaitingKeepGoing
                                              ? '$runningLabel · Keep going?'
                                              : runningLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.buttonText.copyWith(
                                            fontSize: 12.5,
                                            color: AppTheme.labelSecondary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    runningClockText,
                                    style: AppTheme.title2.copyWith(
                                      fontSize: 27,
                                      height: 1.0,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          if (!isStopwatch && onPlus10 != null) ...[
                            ChromaPillButton(
                              key: const Key('dock_plus_10_button'),
                              onTap: onPlus10,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 10,
                              ),
                              child: const Text('+10m'),
                            ),
                            const SizedBox(width: 8),
                          ],
                          ChromaPillButton(
                            key: const Key('dock_finish_button'),
                            solid: true,
                            onTap: onFinish,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 17,
                              vertical: 10,
                            ),
                            child: const Text('Finish'),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Idle Floating Frosted Capsule Bar
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.90),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(
                  color: const Color(0x1009090B),
                  width: 0.75,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 48,
                    offset: const Offset(0, 16),
                    spreadRadius: -12,
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ZenPressable(
                          key: const Key('dock_bottleneck_picker'),
                          onTap: onPickBottleneck,
                          pressedScale: 0.985,
                          child: Container(
                            height: 40,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: AppTheme.pillFill,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            alignment: Alignment.centerLeft,
                            child: Text(
                              bottleneckLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body.copyWith(
                                fontSize: 15,
                                height: 1.15,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ZenPressable(
                        key: const Key('dock_play_button'),
                        onTap: onStart,
                        pressedScale: 0.94,
                        child: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: chatColor,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(
                            CupertinoIcons.play_fill,
                            size: 15,
                            color: playInk,
                          ),
                        ),
                      ),
                      if (showPlusButton && onAddChat != null) ...[
                        const SizedBox(width: 7),
                        ZenPressable(
                          key: const Key('home_add_chat_fab'),
                          onTap: onAddChat,
                          pressedScale: 0.94,
                          child: Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppTheme.pillFill,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: Icon(
                              CupertinoIcons.add,
                              size: 19,
                              color: AppTheme.labelPrimary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      children: [
                        for (int i = 0; i < durationOptions.length; i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          _DurationChip(
                            minutes: durationOptions[i],
                            selected: selectedMinutes == durationOptions[i],
                            onTap: () => onSelectDuration(durationOptions[i]),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DurationChip extends StatelessWidget {
  final int minutes;
  final bool selected;
  final VoidCallback onTap;

  const _DurationChip({
    required this.minutes,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = minutes == 0 ? 'Stopwatch' : '${minutes}m';
    return ZenPressable(
      onTap: onTap,
      pressedScale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? AppTheme.labelPrimary : AppTheme.pillFill,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          label,
          style: AppTheme.buttonText.copyWith(
            fontSize: 12.5,
            fontStyle: FontStyle.normal,
            color: selected ? AppTheme.systemBackground : AppTheme.labelPrimary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
