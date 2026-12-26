import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Scrollable 9-canvas Swiss Editorial Weekly Wrap-Up experience:
/// 8 continuous story chapters + 1 museum-grade Shareable Poster featuring
/// Zen's organic lotus logo and handwritten wordmark.
class WeeklyWrappedScreen extends StatefulWidget {
  final AppDatabase db;
  final DateTime? referenceNow;

  const WeeklyWrappedScreen({
    super.key,
    required this.db,
    this.referenceNow,
  });

  @override
  State<WeeklyWrappedScreen> createState() => _WeeklyWrappedScreenState();
}

class _WeeklyWrappedScreenState extends State<WeeklyWrappedScreen> {
  final PageController _pageController = PageController();
  WeeklyWrappedSnapshot? _snapshot;
  bool _loading = true;
  int _activePage = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final snap = await WeeklyWrappedService.buildSnapshot(
      widget.db,
      now: widget.referenceNow,
    );
    if (snap.isCompletedWeek) {
      unawaited(
        WeeklyWrappedService.markWeekViewed(widget.db, snap.weekStartKey),
      );
    }
    if (mounted) {
      setState(() {
        _snapshot = snap;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final snap = _snapshot;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: SafeArea(
          child: Stack(
            children: [
              if (_loading || snap == null)
                const Center(child: CupertinoActivityIndicator(radius: 13))
              else if (!snap.hasAnyData)
                _EmptyWrappedState(
                  onClose: () => Navigator.of(context).maybePop(),
                )
              else
                PageView(
                  key: const Key('wrapped_page_view'),
                  controller: _pageController,
                  scrollDirection: Axis.vertical,
                  physics: const BouncingScrollPhysics(),
                  onPageChanged: (index) {
                    if (_activePage != index) {
                      HapticFeedback.selectionClick();
                      setState(() => _activePage = index);
                    }
                  },
                  children: [
                    _Page1Consciousness(
                      snapshot: snap,
                      isActive: _activePage == 0,
                    ),
                    _Page2Beginning(
                      snapshot: snap,
                      isActive: _activePage == 1,
                    ),
                    _Page3TheWeek(
                      snapshot: snap,
                      isActive: _activePage == 2,
                    ),
                    _Page4Bottlenecks(
                      snapshot: snap,
                      isActive: _activePage == 3,
                    ),
                    _Page5Rhythm(
                      snapshot: snap,
                      isActive: _activePage == 4,
                    ),
                    _Page6TopChats(
                      snapshot: snap,
                      isActive: _activePage == 5,
                    ),
                    _Page7WeeklyTrajectory(
                      snapshot: snap,
                      isActive: _activePage == 6,
                    ),
                    _Page8AllTimeTrajectory(
                      snapshot: snap,
                      isActive: _activePage == 7,
                    ),
                    _Page9SharePoster(
                      snapshot: snap,
                      isActive: _activePage == 8,
                    ),
                  ],
                ),

              // Whisper-quiet close button (no progress bar or chapter chrome)
              Positioned(
                top: 12,
                right: 18,
                child: GestureDetector(
                  key: const Key('wrapped_close_button'),
                  onTap: () => Navigator.of(context).maybePop(),
                  child: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.secondarySystemBackground
                          .withValues(alpha: 0.85),
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.cardBorder, width: 1),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      Icons.close_rounded,
                      size: 17,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyWrappedState extends StatelessWidget {
  final VoidCallback onClose;

  const _EmptyWrappedState({required this.onClose});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your story begins\nwith one block.',
            style: AppTheme.largeTitle.copyWith(fontSize: 34, height: 1.12),
          ),
          const SizedBox(height: 14),
          Text(
            'Track your first focus session in any chat and come back at the end of the week to see your accumulated conscious time.',
            style: AppTheme.subheadline.copyWith(fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 28),
          GestureDetector(
            onTap: onClose,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.labelPrimary,
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                'Back to Zen',
                style: AppTheme.headline.copyWith(
                  fontSize: 14.5,
                  color: AppTheme.systemBackground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 1 — CONSCIOUSNESS (Linear-Proportional Nested Circles)
 * ==========================================================================*/
class _Page1Consciousness extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page1Consciousness({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page1Consciousness> createState() => _Page1ConsciousnessState();
}

class _Page1ConsciousnessState extends State<_Page1Consciousness>
    with SingleTickerProviderStateMixin {
  String? _selectedChatId;
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 950),
    );
    if (widget.isActive) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _Page1Consciousness oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chats = widget.snapshot.rankedChats;
    final positiveChats =
        chats.where((c) => c.allTimeMinutes > 0).take(5).toList();
    final maxMinutes = positiveChats.isNotEmpty
        ? positiveChats.first.allTimeMinutes
        : 1;
    final selected = _selectedChatId == null
        ? null
        : chats.cast<WrappedChatRank?>().firstWhere(
              (c) => c?.habitId == _selectedChatId,
              orElse: () => null,
            );
    final heroHours =
        selected?.allTimeHours ?? widget.snapshot.totalAccumulatedHours;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FadeTransition(
            opacity: CurvedAnimation(
              parent: _ctrl,
              curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      '$heroHours',
                      key: const Key('wrapped_all_time_hours'),
                      style: AppTheme.largeTitle.copyWith(
                        fontSize: 74,
                        height: 0.95,
                        letterSpacing: -3.2,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      heroHours == 1 ? 'hour' : 'hours',
                      style: AppTheme.largeTitle.copyWith(
                        fontSize: 30,
                        color: AppTheme.labelSecondary,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  selected?.name ?? 'Your accumulated consciousness.',
                  style: AppTheme.subheadline.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),

          // Centered linear-proportional nested circles
          Expanded(
            child: Center(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final maxD = math.min(
                    math.min(constraints.maxWidth, constraints.maxHeight - 16),
                    276.0,
                  );
                  return SizedBox(
                    width: maxD,
                    height: maxD,
                    child: AnimatedBuilder(
                      animation: _ctrl,
                      builder: (context, _) {
                        return Stack(
                          alignment: Alignment.bottomCenter,
                          children: [
                            for (int i = 0; i < positiveChats.length; i++)
                              _buildNestedCircle(
                                chat: positiveChats[i],
                                index: i,
                                all: positiveChats,
                                maxD: maxD,
                                maxMinutes: maxMinutes,
                                selectedId: _selectedChatId,
                              ),
                          ],
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ),

          // Clean 4-chat integer hours footer row + subtle scroll cue
          Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: chats.map((c) {
              final isSel = _selectedChatId == c.habitId;
              final dimmed = _selectedChatId != null && !isSel;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  setState(() {
                    _selectedChatId = isSel ? null : c.habitId;
                  });
                },
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 180),
                  opacity: dimmed ? 0.35 : 1.0,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: c.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${c.allTimeHours}h',
                        style: AppTheme.caption1.copyWith(
                          fontFamily:
                              isSel ? AppTheme.headingFont : AppTheme.bodyFont,
                          fontWeight:
                              isSel ? FontWeight.w500 : FontWeight.w400,
                          color: isSel
                              ? AppTheme.labelPrimary
                              : AppTheme.labelSecondary,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 14),
          Center(
            child: Icon(
              Icons.keyboard_arrow_down_rounded,
              size: 18,
              color: AppTheme.labelTertiary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNestedCircle({
    required WrappedChatRank chat,
    required int index,
    required List<WrappedChatRank> all,
    required double maxD,
    required int maxMinutes,
    required String? selectedId,
  }) {
    final start = (index * 0.12).clamp(0.0, 0.5);
    final end = (start + 0.55).clamp(0.0, 1.0);
    final t = Curves.easeOutCubic.transform(
      ((_ctrl.value - start) / (end - start)).clamp(0.0, 1.0),
    );

    // Strictly linear proportion to committed time share
    final d = math.max(24.0, maxD * (chat.allTimeMinutes / maxMinutes));
    final nextD = index < all.length - 1
        ? math.max(24.0, maxD * (all[index + 1].allTimeMinutes / maxMinutes))
        : 0.0;
    final bandH = d - nextD;
    final isInnermost = index == all.length - 1;
    final showLabel = bandH >= 22 || (isInnermost && d >= 56);
    final labelTop = isInnermost
        ? ((d - 16) / 2).clamp(6.0, d)
        : ((bandH - 14) / 2).clamp(5.0, bandH);

    final isSel = selectedId == chat.habitId;
    final dimmed = selectedId != null && !isSel;
    final onColor =
        chat.color.computeLuminance() > 0.52 ? const Color(0xFF111114) : Colors.white;

    return Positioned(
      bottom: 0,
      child: Transform.scale(
        scale: 0.72 + 0.28 * t,
        alignment: Alignment.bottomCenter,
        child: Opacity(
          opacity: t * (dimmed ? 0.22 : 0.96),
          child: GestureDetector(
            onTap: () {
              setState(() {
                _selectedChatId = isSel ? null : chat.habitId;
              });
            },
            child: Container(
              width: d,
              height: d,
              decoration: BoxDecoration(
                color: chat.color,
                shape: BoxShape.circle,
                border: Border.all(
                  color: AppTheme.systemBackground,
                  width: isSel ? 2.5 : 1.5,
                ),
              ),
              alignment: Alignment.topCenter,
              child: showLabel
                  ? Padding(
                      padding: EdgeInsets.only(top: labelTop),
                      child: Text(
                        '${chat.shortName} ${chat.allTimeHours}h',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.caption2.copyWith(
                          fontFamily: AppTheme.headingFont,
                          fontWeight: FontWeight.w500,
                          fontSize: isInnermost ? 12 : 11,
                          color: onColor,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/* ============================================================================
 * PAGE 2 — THE BEGINNING (2-beat choreographed origin reveal)
 * ==========================================================================*/
class _Page2Beginning extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page2Beginning({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page2Beginning> createState() => _Page2BeginningState();
}

class _Page2BeginningState extends State<_Page2Beginning> {
  bool _beat1 = false;
  bool _beat2 = false;
  Timer? _t1;
  Timer? _t2;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _start();
  }

  @override
  void didUpdateWidget(covariant _Page2Beginning oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _start();
    }
  }

  void _start() {
    _t1?.cancel();
    _t2?.cancel();
    setState(() {
      _beat1 = false;
      _beat2 = false;
    });
    _t1 = Timer(const Duration(milliseconds: 90), () {
      if (mounted) setState(() => _beat1 = true);
    });
    _t2 = Timer(const Duration(milliseconds: 1150), () {
      if (mounted) setState(() => _beat2 = true);
    });
  }

  @override
  void dispose() {
    _t1?.cancel();
    _t2?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final earliest = widget.snapshot.earliestSessionAt;
    final dateStr = earliest != null
        ? DateFormat('MMMM d · h:mm a').format(earliest)
        : 'Day one';
    final bnTitle = widget.snapshot.firstBottleneckTitle ?? 'Your first block';
    final chatName = widget.snapshot.firstBottleneckChatName ?? 'Zen';
    final chatColor =
        widget.snapshot.firstBottleneckColor ?? AppTheme.labelPrimary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 620),
            curve: Curves.easeOutCubic,
            opacity: _beat1 ? (_beat2 ? 0.52 : 1.0) : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              offset: _beat1
                  ? (_beat2 ? const Offset(0, -0.08) : Offset.zero)
                  : const Offset(0, 0.16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Let's start at the very beginning.",
                    style: AppTheme.subheadline.copyWith(fontSize: 16),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    dateStr,
                    key: const Key('wrapped_beginning_timestamp'),
                    style: AppTheme.largeTitle.copyWith(
                      fontSize: 28,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 44),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 650),
            curve: Curves.easeOutCubic,
            opacity: _beat2 ? 1.0 : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 650),
              curve: Curves.easeOutCubic,
              offset: _beat2 ? Offset.zero : const Offset(0, 0.16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(
                    height: 0.75,
                    thickness: 0.75,
                    color: AppTheme.separator,
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'The first bottleneck of your life started was',
                    style: AppTheme.subheadline.copyWith(fontSize: 14.5),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    '“$bnTitle”',
                    key: const Key('wrapped_first_bottleneck'),
                    style: AppTheme.largeTitle.copyWith(
                      fontSize: 34,
                      height: 1.12,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Container(
                        width: 13,
                        height: 13,
                        decoration: BoxDecoration(
                          color: chatColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        chatName,
                        style: AppTheme.subheadline.copyWith(fontSize: 14.5),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 3 — THE WEEK (1 -> N hours upward count + cycling words)
 * ==========================================================================*/
class _Page3TheWeek extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page3TheWeek({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page3TheWeek> createState() => _Page3TheWeekState();
}

class _Page3TheWeekState extends State<_Page3TheWeek>
    with SingleTickerProviderStateMixin {
  static const List<String> _words = [
    'Nice',
    'Solid',
    'Good job',
    'Bravo',
    'Relentless',
    'Stupendous',
  ];

  late final AnimationController _countCtrl;
  bool _introIn = false;
  bool _tallyIn = false;
  bool _closeIn = false;
  Timer? _t1;
  Timer? _t2;

  @override
  void initState() {
    super.initState();
    _countCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && mounted) {
          setState(() => _closeIn = true);
        }
      });
    if (widget.isActive) _start();
  }

  @override
  void didUpdateWidget(covariant _Page3TheWeek oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _start();
    }
  }

  void _start() {
    _t1?.cancel();
    _t2?.cancel();
    _countCtrl.reset();
    setState(() {
      _introIn = false;
      _tallyIn = false;
      _closeIn = false;
    });
    _t1 = Timer(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _introIn = true);
    });
    _t2 = Timer(const Duration(milliseconds: 950), () {
      if (!mounted) return;
      setState(() => _tallyIn = true);
      _countCtrl.forward(from: 0);
    });
  }

  @override
  void dispose() {
    _t1?.cancel();
    _t2?.cancel();
    _countCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetHours = widget.snapshot.weekTotalHours;
    final targetWordsCount = targetHours >= 20
        ? _words.length
        : (targetHours >= 10 ? 4 : (targetHours >= 4 ? 3 : 2));
    final activeWords = _words.sublist(0, targetWordsCount);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 620),
            opacity: _introIn ? (_tallyIn ? 0.45 : 1.0) : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 620),
              curve: Curves.easeOutCubic,
              offset: _introIn
                  ? (_tallyIn ? const Offset(0, -0.1) : Offset.zero)
                  : const Offset(0, 0.16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'You lived a lot this week.',
                    style: AppTheme.largeTitle.copyWith(fontSize: 30),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'We kept a tally.',
                    style: AppTheme.subheadline.copyWith(fontSize: 16),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 44),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 560),
            opacity: _tallyIn ? 1.0 : 0.0,
            child: AnimatedSlide(
              duration: const Duration(milliseconds: 560),
              curve: Curves.easeOutCubic,
              offset: _tallyIn ? Offset.zero : const Offset(0, 0.15),
              child: AnimatedBuilder(
                animation: _countCtrl,
                builder: (context, _) {
                  final t = _countCtrl.value;
                  final eased = 1.0 - math.pow(1.0 - t, 2.7).toDouble();
                  final displayHours = targetHours <= 0
                      ? 0
                      : math.max(
                          1,
                          (1 + eased * (targetHours - 1)).round(),
                        );
                  final wordIdx = math.min(
                    activeWords.length - 1,
                    (t * activeWords.length).floor(),
                  );
                  final currentWord = activeWords[wordIdx];

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: Text(
                          currentWord,
                          key: ValueKey(currentWord),
                          style: AppTheme.title3.copyWith(
                            fontSize: 19,
                            color: AppTheme.systemGreen,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '$displayHours',
                            key: const Key('wrapped_week_hours_counter'),
                            style: AppTheme.largeTitle.copyWith(
                              fontSize: 90,
                              height: 0.94,
                              letterSpacing: -4.2,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            displayHours == 1 ? 'hour' : 'hours',
                            style: AppTheme.largeTitle.copyWith(
                              fontSize: 30,
                              color: AppTheme.labelSecondary,
                              letterSpacing: -0.8,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 28),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 500),
                        opacity: _closeIn ? 1.0 : 0.0,
                        child: Text(
                          'You lived your life.',
                          style: AppTheme.subheadline.copyWith(fontSize: 16),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 4 — BOTTLENECKS (Optically centered: count -> #1 spotlight -> Top 5)
 * ==========================================================================*/
class _Page4Bottlenecks extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page4Bottlenecks({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page4Bottlenecks> createState() => _Page4BottlenecksState();
}

class _Page4BottlenecksState extends State<_Page4Bottlenecks> {
  bool _s1 = false;
  bool _s2 = false;
  bool _s3 = false;
  Timer? _t1;
  Timer? _t2;
  Timer? _t3;

  @override
  void initState() {
    super.initState();
    if (widget.isActive) _start();
  }

  @override
  void didUpdateWidget(covariant _Page4Bottlenecks oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _start();
  }

  void _start() {
    _t1?.cancel();
    _t2?.cancel();
    _t3?.cancel();
    setState(() {
      _s1 = false;
      _s2 = false;
      _s3 = false;
    });
    _t1 = Timer(const Duration(milliseconds: 80), () {
      if (mounted) setState(() => _s1 = true);
    });
    _t2 = Timer(const Duration(milliseconds: 650), () {
      if (mounted) setState(() => _s2 = true);
    });
    _t3 = Timer(const Duration(milliseconds: 1150), () {
      if (mounted) setState(() => _s3 = true);
    });
  }

  @override
  void dispose() {
    _t1?.cancel();
    _t2?.cancel();
    _t3?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.snapshot.distinctBottlenecksCount;
    final top = widget.snapshot.topBottlenecks;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 36, 28, 48),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedOpacity(
            duration: const Duration(milliseconds: 520),
            opacity: _s1 ? 1.0 : 0.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count == 1
                      ? 'You stayed with 1 bottleneck.'
                      : 'You jumped between $count bottlenecks.',
                  style: AppTheme.title2.copyWith(fontSize: 25, height: 1.2),
                ),
                const SizedBox(height: 6),
                Text(
                  count > 1
                      ? 'Your calves must be sore.'
                      : 'Pure single-minded focus.',
                  style: AppTheme.subheadline.copyWith(fontSize: 15),
                ),
              ],
            ),
          ),
          if (top.isNotEmpty) ...[
            const SizedBox(height: 36),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 560),
              opacity: _s2 ? 1.0 : 0.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 560),
                curve: Curves.easeOutCubic,
                offset: _s2 ? Offset.zero : const Offset(0, 0.14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'But one stood out the most.',
                      style: AppTheme.subheadline.copyWith(fontSize: 14.5),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      top.first.title,
                      key: const Key('wrapped_top_bottleneck'),
                      style: AppTheme.largeTitle.copyWith(
                        fontSize: 31,
                        height: 1.12,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: top.first.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 9),
                        Text(
                          '${top.first.formattedDuration} dedicated',
                          style: AppTheme.headline.copyWith(
                            fontSize: 14,
                            color: AppTheme.labelSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
            AnimatedOpacity(
              duration: const Duration(milliseconds: 560),
              opacity: _s3 ? 1.0 : 0.0,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 560),
                curve: Curves.easeOutCubic,
                offset: _s3 ? Offset.zero : const Offset(0, 0.12),
                child: Column(
                  children: [
                    for (int i = 0; i < top.length; i++) ...[
                      Divider(
                        height: 0.75,
                        thickness: 0.75,
                        color: AppTheme.separator,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 24,
                              child: Text(
                                '0${i + 1}',
                                style: AppTheme.caption1.copyWith(
                                  fontFamily: AppTheme.headingFont,
                                  fontWeight: FontWeight.w500,
                                  color: i == 0
                                      ? AppTheme.labelPrimary
                                      : AppTheme.labelTertiary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              width: 9,
                              height: 9,
                              decoration: BoxDecoration(
                                color: top[i].color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Text(
                                top[i].title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: i == 0
                                    ? AppTheme.headline.copyWith(fontSize: 14.5)
                                    : AppTheme.subheadline.copyWith(
                                        fontSize: 14.5,
                                        color: AppTheme.labelSecondary,
                                      ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              top[i].formattedDuration,
                              style: AppTheme.headline.copyWith(
                                fontSize: 14,
                                color: i == 0
                                    ? AppTheme.labelPrimary
                                    : AppTheme.labelSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 5 — YOUR RHYTHM ("When you come alive." -> Morning/Afternoon/Evening/Night)
 * ==========================================================================*/
class _Page5Rhythm extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page5Rhythm({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page5Rhythm> createState() => _Page5RhythmState();
}

class _Page5RhythmState extends State<_Page5Rhythm>
    with SingleTickerProviderStateMixin {
  late String _selectedId;
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.snapshot.dominantRhythm.id;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 780),
    );
    if (widget.isActive) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _Page5Rhythm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) {
      _ctrl.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final periods = widget.snapshot.rhythmPeriods;
    final selected = periods.firstWhere(
      (r) => r.id == _selectedId,
      orElse: () => widget.snapshot.dominantRhythm,
    );
    final maxPct = math.max(
      1,
      periods.fold<int>(0, (m, r) => r.percentage > m ? r.percentage : m),
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 44, 28, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            'When you come alive.',
            style: AppTheme.subheadline.copyWith(fontSize: 16),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                selected.label,
                key: const Key('wrapped_rhythm_label'),
                style: AppTheme.largeTitle.copyWith(
                  fontSize: 64,
                  height: 0.98,
                  letterSpacing: -2.8,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${selected.windowLabel} · ${selected.percentage}% of your week',
                style: AppTheme.subheadline.copyWith(
                  fontSize: 14.5,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              final t = Curves.easeOutCubic.transform(_ctrl.value);
              return Column(
                children: [
                  SizedBox(
                    height: 175,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: periods.map((r) {
                        final isSel = r.id == selected.id;
                        final ratio = r.percentage > 0
                            ? (r.percentage / maxPct).clamp(0.14, 1.0)
                            : 0.06;
                        return Expanded(
                          child: GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => setState(() => _selectedId = r.id),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${r.percentage}%',
                                  style: AppTheme.caption1.copyWith(
                                    fontFamily: AppTheme.headingFont,
                                    fontWeight: FontWeight.w500,
                                    color: isSel
                                        ? AppTheme.labelPrimary
                                        : AppTheme.labelTertiary,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Container(
                                  width: 42,
                                  height: (128 * ratio * t).clamp(5.0, 128.0),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? AppTheme.labelPrimary
                                        : AppTheme.tertiarySystemBackground,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Divider(
                    height: 0.75,
                    thickness: 0.75,
                    color: AppTheme.separator,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: periods.map((r) {
                      final isSel = r.id == selected.id;
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => setState(() => _selectedId = r.id),
                          child: Center(
                            child: Text(
                              r.label,
                              style: AppTheme.caption1.copyWith(
                                fontFamily: isSel
                                    ? AppTheme.headingFont
                                    : AppTheme.bodyFont,
                                fontWeight:
                                    isSel ? FontWeight.w500 : FontWeight.w400,
                                color: isSel
                                    ? AppTheme.labelPrimary
                                    : AppTheme.labelTertiary,
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 6 — TOP THINGS YOU DEDICATED YOUR TIME (4 chats, integer hours, ▲/▼)
 * ==========================================================================*/
class _Page6TopChats extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page6TopChats({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page6TopChats> createState() => _Page6TopChatsState();
}

class _Page6TopChatsState extends State<_Page6TopChats>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    );
    if (widget.isActive) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _Page6TopChats oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chats = widget.snapshot.rankedChats;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 48, 28, 44),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top things you dedicated your time.',
            style: AppTheme.largeTitle.copyWith(fontSize: 30, height: 1.15),
          ),
          const SizedBox(height: 24),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                child: AnimatedBuilder(
                  animation: _ctrl,
                  builder: (context, _) {
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (int i = 0; i < chats.length; i++) ...[
                          if (i > 0)
                            Divider(
                              height: 0.75,
                              thickness: 0.75,
                              color: AppTheme.separator,
                            ),
                          _buildRow(chats[i], i),
                        ],
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRow(WrappedChatRank c, int index) {
    final start = (index * 0.14).clamp(0.0, 0.5);
    final end = (start + 0.5).clamp(0.0, 1.0);
    final t = Curves.easeOutCubic.transform(
      ((_ctrl.value - start) / (end - start)).clamp(0.0, 1.0),
    );

    final showTriangle = c.rankDelta != 0;
    final movedUp = c.rankDelta > 0;

    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, (1 - t) * 18),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 19),
          child: Row(
            children: [
              SizedBox(
                width: 28,
                child: Text(
                  '0${index + 1}',
                  style: AppTheme.headline.copyWith(
                    fontSize: 16,
                    color: index == 0
                        ? AppTheme.labelPrimary
                        : AppTheme.labelTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: c.color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  c.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.headline.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 12),
              Text(
                '${c.allTimeHours}h',
                key: Key('wrapped_rank_hours_${c.habitId}'),
                style: AppTheme.title2.copyWith(
                  fontSize: 23,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 14,
                child: showTriangle
                    ? Text(
                        movedUp ? '▲' : '▼',
                        textAlign: TextAlign.center,
                        style: AppTheme.caption2.copyWith(
                          fontSize: 11,
                          color: movedUp
                              ? AppTheme.systemGreen
                              : AppTheme.systemRed,
                        ),
                      )
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/* ============================================================================
 * PAGE 7 — ZEN: WEEKLY TRAJECTORY (Animated Daily Curve Mon..Sun)
 * ==========================================================================*/
class _Page7WeeklyTrajectory extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page7WeeklyTrajectory({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page7WeeklyTrajectory> createState() => _Page7WeeklyTrajectoryState();
}

class _Page7WeeklyTrajectoryState extends State<_Page7WeeklyTrajectory>
    with SingleTickerProviderStateMixin {
  int _selectedIdx = 6;
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    final pts = widget.snapshot.weeklyDailyPoints;
    _selectedIdx = pts.isNotEmpty ? pts.length - 1 : 0;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    );
    if (widget.isActive) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _Page7WeeklyTrajectory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.snapshot.weeklyDailyPoints;
    final sel = pts.isNotEmpty
        ? pts[_selectedIdx.clamp(0, pts.length - 1)]
        : null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 48, 28, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'How this week unfolded.',
            style: AppTheme.largeTitle.copyWith(fontSize: 30, height: 1.15),
          ),
          const SizedBox(height: 10),
          Text(
            '+${widget.snapshot.weekTotalHours} hours accumulated across seven days',
            style: AppTheme.subheadline.copyWith(
              fontSize: 14.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              return _AnimatedTrajectoryGraph(
                values: pts.map((e) => e.incHours).toList(),
                valueLabels: pts.map((e) => e.formattedInc).toList(),
                axisLabels: pts.map((e) => e.dayLabel).toList(),
                selectedIndex: _selectedIdx,
                highlightLastColumn: false,
                progress: Curves.easeOutCubic.transform(_ctrl.value),
                onSelectIndex: (i) => setState(() => _selectedIdx = i),
              );
            },
          ),
          const Spacer(),
          Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Running conscious total',
                style: AppTheme.caption1,
              ),
              Text(
                '${widget.snapshot.cumulativeBeforeWeekHours}h → ${sel?.cumHours ?? widget.snapshot.totalAccumulatedHours}h',
                style: AppTheme.caption1.copyWith(
                  fontFamily: AppTheme.headingFont,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.labelPrimary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * PAGE 8 — ZEN: ALL-TIME TRAJECTORY (Historical Weekly Curve)
 * ==========================================================================*/
class _Page8AllTimeTrajectory extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page8AllTimeTrajectory({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page8AllTimeTrajectory> createState() =>
      _Page8AllTimeTrajectoryState();
}

class _Page8AllTimeTrajectoryState extends State<_Page8AllTimeTrajectory>
    with SingleTickerProviderStateMixin {
  int _selectedIdx = 0;
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    final pts = widget.snapshot.allTimeWeeklyPoints;
    _selectedIdx = pts.isNotEmpty ? pts.length - 1 : 0;
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1150),
    );
    if (widget.isActive) _ctrl.forward();
  }

  @override
  void didUpdateWidget(covariant _Page8AllTimeTrajectory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isActive && !oldWidget.isActive) _ctrl.forward(from: 0);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pts = widget.snapshot.allTimeWeeklyPoints;
    final weekCount = pts.length;

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 48, 28, 36),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Your consciousness, over time.',
            style: AppTheme.largeTitle.copyWith(fontSize: 30, height: 1.15),
          ),
          const SizedBox(height: 10),
          Text(
            '${widget.snapshot.totalAccumulatedHours} hours across $weekCount ${weekCount == 1 ? 'week' : 'weeks'}',
            style: AppTheme.subheadline.copyWith(
              fontSize: 14.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const Spacer(),
          AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) {
              return _AnimatedTrajectoryGraph(
                values: pts.map((e) => e.incHours).toList(),
                valueLabels: pts.map((e) => e.formattedInc).toList(),
                axisLabels: pts.map((e) => e.weekTag).toList(),
                selectedIndex: _selectedIdx,
                highlightLastColumn: true,
                progress: Curves.easeOutCubic.transform(_ctrl.value),
                onSelectIndex: (i) => setState(() => _selectedIdx = i),
              );
            },
          ),
          const Spacer(),
          Divider(height: 0.75, thickness: 0.75, color: AppTheme.separator),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "This week's share of history",
                style: AppTheme.caption1,
              ),
              Text(
                '+${widget.snapshot.weekTotalHours}h → ${widget.snapshot.totalAccumulatedHours}h',
                style: AppTheme.caption1.copyWith(
                  fontFamily: AppTheme.headingFont,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.systemGreen,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/* ============================================================================
 * SHARED ANIMATED TRAJECTORY GRAPH (0-based truthful curve + tappable nodes)
 * ==========================================================================*/
class _AnimatedTrajectoryGraph extends StatelessWidget {
  final List<double> values;
  final List<String> valueLabels;
  final List<String> axisLabels;
  final int selectedIndex;
  final bool highlightLastColumn;
  final double progress;
  final ValueChanged<int> onSelectIndex;

  const _AnimatedTrajectoryGraph({
    required this.values,
    required this.valueLabels,
    required this.axisLabels,
    required this.selectedIndex,
    required this.highlightLastColumn,
    required this.progress,
    required this.onSelectIndex,
  });

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) {
      return const SizedBox(height: 190);
    }

    final maxVal = math.max(
      1.0,
      values.fold<double>(0.0, (m, v) => v > m ? v : m) * 1.22,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportW = constraints.maxWidth;
        final count = values.length;
        const sidePad = 22.0;
        const slotMinW = 48.0;
        final contentW = count > 7
            ? math.max(viewportW, sidePad * 2 + (count - 1) * slotMinW)
            : viewportW;

        const chartH = 190.0;
        const topPad = 28.0;
        const bottomPad = 14.0;
        const axisH = 26.0;
        final plotH = chartH - topPad - bottomPad;

        double xFor(int i) {
          if (count == 1) return contentW / 2;
          return sidePad + ((contentW - sidePad * 2) * i / (count - 1));
        }

        double yFor(double v) {
          final ratio = (v / maxVal).clamp(0.0, 1.0);
          return topPad + plotH * (1.0 - ratio);
        }

        final points = List.generate(
          count,
          (i) => Offset(xFor(i), yFor(values[i])),
        );

        final canvas = SizedBox(
          width: contentW,
          height: chartH + axisH,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              CustomPaint(
                size: Size(contentW, chartH),
                painter: _TrajectoryLinePainter(
                  points: points,
                  progress: progress,
                  lineColor: AppTheme.labelPrimary,
                  baselineColor: AppTheme.separator,
                  accentColor: AppTheme.systemGreen,
                  bgColor: AppTheme.systemBackground,
                  selectedIndex: selectedIndex,
                  highlightLastColumn: highlightLastColumn,
                  topPad: topPad,
                  bottomY: topPad + plotH,
                ),
              ),
              for (int i = 0; i < count; i++)
                Positioned(
                  left: (points[i].dx - 24).clamp(0.0, contentW - 48),
                  top: 0,
                  width: 48,
                  height: chartH + axisH,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSelectIndex(i),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned(
                          left: 0,
                          right: 0,
                          top: (points[i].dy - 24).clamp(0.0, chartH - 24),
                          child: Opacity(
                            opacity: progress,
                            child: Text(
                              valueLabels[i],
                              textAlign: TextAlign.center,
                              style: AppTheme.caption2.copyWith(
                                fontFamily: i == selectedIndex ||
                                        (highlightLastColumn && i == count - 1)
                                    ? AppTheme.headingFont
                                    : AppTheme.bodyFont,
                                fontWeight: i == selectedIndex ||
                                        (highlightLastColumn && i == count - 1)
                                    ? FontWeight.w500
                                    : FontWeight.w400,
                                color: highlightLastColumn && i == count - 1
                                    ? AppTheme.systemGreen
                                    : (i == selectedIndex
                                        ? AppTheme.labelPrimary
                                        : AppTheme.labelSecondary),
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          right: 0,
                          top: chartH + 4,
                          child: Text(
                            axisLabels[i],
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.caption2.copyWith(
                              fontFamily: i == selectedIndex ||
                                      (highlightLastColumn && i == count - 1)
                                  ? AppTheme.headingFont
                                  : AppTheme.bodyFont,
                              fontWeight: i == selectedIndex ||
                                      (highlightLastColumn && i == count - 1)
                                  ? FontWeight.w500
                                  : FontWeight.w400,
                              color: i == selectedIndex ||
                                      (highlightLastColumn && i == count - 1)
                                  ? AppTheme.labelPrimary
                                  : AppTheme.labelTertiary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );

        if (contentW > viewportW + 1) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            reverse: true,
            physics: const BouncingScrollPhysics(),
            child: canvas,
          );
        }
        return canvas;
      },
    );
  }
}

class _TrajectoryLinePainter extends CustomPainter {
  final List<Offset> points;
  final double progress;
  final Color lineColor;
  final Color baselineColor;
  final Color accentColor;
  final Color bgColor;
  final int selectedIndex;
  final bool highlightLastColumn;
  final double topPad;
  final double bottomY;

  _TrajectoryLinePainter({
    required this.points,
    required this.progress,
    required this.lineColor,
    required this.baselineColor,
    required this.accentColor,
    required this.bgColor,
    required this.selectedIndex,
    required this.highlightLastColumn,
    required this.topPad,
    required this.bottomY,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;

    // 0-based baseline hairline
    canvas.drawLine(
      Offset(points.first.dx, bottomY),
      Offset(points.last.dx, bottomY),
      Paint()
        ..color = baselineColor
        ..strokeWidth = 1.0,
    );

    // Optional soft current-week highlight band on Page 8
    if (highlightLastColumn) {
      final lastX = points.last.dx;
      final rect = RRect.fromRectAndRadius(
        Rect.fromLTRB(lastX - 16, topPad - 8, lastX + 16, bottomY),
        const Radius.circular(8),
      );
      canvas.drawRRect(
        rect,
        Paint()..color = accentColor.withValues(alpha: 0.11 * progress),
      );
    }

    if (points.length >= 2) {
      final fullPath = Path()..moveTo(points.first.dx, points.first.dy);
      for (int i = 1; i < points.length; i++) {
        fullPath.lineTo(points[i].dx, points[i].dy);
      }

      // Soft area fill fading in
      final areaPath = Path.from(fullPath)
        ..lineTo(points.last.dx, bottomY)
        ..lineTo(points.first.dx, bottomY)
        ..close();
      canvas.drawPath(
        areaPath,
        Paint()
          ..color = lineColor.withValues(alpha: 0.06 * progress)
          ..style = PaintingStyle.fill,
      );

      // Animated stroke draw via PathMetrics
      final strokePaint = Paint()
        ..color = lineColor
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke;

      for (final metric in fullPath.computeMetrics()) {
        final partial = metric.extractPath(0, metric.length * progress);
        canvas.drawPath(partial, strokePaint);
      }
    }

    // Nodes
    for (int i = 0; i < points.length; i++) {
      final pt = points[i];
      final isLastAccent = highlightLastColumn && i == points.length - 1;
      final isSel = i == selectedIndex;
      final col = isLastAccent ? accentColor : lineColor;
      final radius = isSel ? 5.2 : 3.2;

      canvas.drawCircle(
        pt,
        radius,
        Paint()
          ..color = (isSel || isLastAccent) ? col : bgColor
          ..style = PaintingStyle.fill,
      );
      canvas.drawCircle(
        pt,
        radius,
        Paint()
          ..color = col
          ..strokeWidth = 2.0
          ..style = PaintingStyle.stroke,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _TrajectoryLinePainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.points != points;
  }
}

/* ============================================================================
 * PAGE 9 — SHAREABLE SWISS POSTER (With Real Zen Lotus Logo + Organic ZEN)
 * ==========================================================================*/
class _Page9SharePoster extends StatefulWidget {
  final WeeklyWrappedSnapshot snapshot;
  final bool isActive;

  const _Page9SharePoster({
    required this.snapshot,
    required this.isActive,
  });

  @override
  State<_Page9SharePoster> createState() => _Page9SharePosterState();
}

class _Page9SharePosterState extends State<_Page9SharePoster> {
  final GlobalKey _posterBoundaryKey = GlobalKey();
  late bool _posterDark;
  bool _sharing = false;

  @override
  void initState() {
    super.initState();
    _posterDark = AppTheme.isDark;
  }

  Future<void> _handleSharePoster() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final boundary = _posterBoundaryKey.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (boundary == null) return;
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return;

      final dir = await getTemporaryDirectory();
      final outPath = p.join(
        dir.path,
        'zen_wrapped_${widget.snapshot.weekStartKey}.png',
      );
      await File(outPath).writeAsBytes(byteData.buffer.asUint8List());
      await Share.shareXFiles([XFile(outPath)]);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not export poster image.')),
        );
      }
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = _posterDark ? const Color(0xFF09090B) : const Color(0xFFF7F7F5);
    final ink1 =
        _posterDark ? const Color(0xFFF4F4F6) : const Color(0xFF111114);
    final ink2 =
        _posterDark ? const Color(0xFF94949E) : const Color(0xFF63636B);
    final ink3 =
        _posterDark ? const Color(0xFF5A5A64) : const Color(0xFF94949E);
    final sep = _posterDark
        ? const Color(0x14FFFFFF)
        : const Color(0x14000000);
    final border = _posterDark
        ? const Color(0x18FFFFFF)
        : const Color(0x14000000);

    final chats = widget.snapshot.rankedChats;
    final positiveChats =
        chats.where((c) => c.allTimeMinutes > 0).take(5).toList();
    final maxMinutes = positiveChats.isNotEmpty
        ? positiveChats.first.allTimeMinutes
        : 1;
    const circleBoxSize = 128.0;

    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 42, 22, 26),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: RepaintBoundary(
                key: _posterBoundaryKey,
                child: Container(
                  key: const Key('wrapped_share_poster'),
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: bg,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: border, width: 1),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Real Zen Lotus Logo + Real Organic Wordmark
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/images/zen_lotus.png',
                                key: const Key('poster_zen_lotus'),
                                width: 26,
                                height: 26,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                color: ink1,
                                colorBlendMode: BlendMode.srcIn,
                              ),
                              const SizedBox(width: 9),
                              Image.asset(
                                'assets/images/zen_wordmark.png',
                                key: const Key('poster_zen_wordmark'),
                                height: 21,
                                fit: BoxFit.contain,
                                filterQuality: FilterQuality.high,
                                color: ink1,
                                colorBlendMode: BlendMode.srcIn,
                              ),
                            ],
                          ),
                          Text(
                            widget.snapshot.weekRangeLabel,
                            style: AppTheme.caption1.copyWith(
                              color: ink3,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),
                      Divider(height: 0.75, thickness: 0.75, color: sep),
                      const SizedBox(height: 22),

                      // Asymmetric Centerpiece: Hours Left + Proportional Nested Circles Right
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'This week',
                                style: AppTheme.caption1.copyWith(color: ink3),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.snapshot.weekTotalHours}h',
                                style: AppTheme.largeTitle.copyWith(
                                  fontSize: 44,
                                  height: 0.96,
                                  letterSpacing: -1.8,
                                  color: ink1,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'All-time',
                                style: AppTheme.caption1.copyWith(color: ink3),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${widget.snapshot.totalAccumulatedHours}h',
                                style: AppTheme.title2.copyWith(
                                  fontSize: 24,
                                  color: ink1,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(
                            width: circleBoxSize,
                            height: circleBoxSize,
                            child: Stack(
                              alignment: Alignment.bottomCenter,
                              children: [
                                for (final c in positiveChats)
                                  Positioned(
                                    bottom: 0,
                                    child: Container(
                                      width: math.max(
                                        12.0,
                                        circleBoxSize *
                                            (c.allTimeMinutes / maxMinutes),
                                      ),
                                      height: math.max(
                                        12.0,
                                        circleBoxSize *
                                            (c.allTimeMinutes / maxMinutes),
                                      ),
                                      decoration: BoxDecoration(
                                        color: c.color,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: bg,
                                          width: 1.5,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),
                      Divider(height: 0.75, thickness: 0.75, color: sep),
                      const SizedBox(height: 18),

                      // 2x2 Clean Integer Breakdown
                      Wrap(
                        spacing: 18,
                        runSpacing: 10,
                        children: chats.map((c) {
                          return SizedBox(
                            width: 120,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 9,
                                        height: 9,
                                        decoration: BoxDecoration(
                                          color: c.color,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 7),
                                      Expanded(
                                        child: Text(
                                          c.shortName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.caption1
                                              .copyWith(color: ink2),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  '${c.allTimeHours}h',
                                  style: AppTheme.caption1.copyWith(
                                    fontFamily: AppTheme.headingFont,
                                    fontWeight: FontWeight.w500,
                                    color: ink1,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 20),
                      Divider(height: 0.75, thickness: 0.75, color: sep),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${widget.snapshot.dominantRhythm.label} rhythm',
                            style: AppTheme.caption2.copyWith(color: ink3),
                          ),
                          Text(
                            'Conscious time',
                            style: AppTheme.caption2.copyWith(color: ink3),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // Dark/Light Poster Toggle + Share Button
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: AppTheme.secondarySystemBackground,
                  borderRadius: BorderRadius.circular(100),
                  border: Border.all(color: AppTheme.cardBorder, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PosterThemePill(
                      label: 'Dark',
                      selected: _posterDark,
                      onTap: () => setState(() => _posterDark = true),
                    ),
                    _PosterThemePill(
                      label: 'Light',
                      selected: !_posterDark,
                      onTap: () => setState(() => _posterDark = false),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  key: const Key('wrapped_share_button'),
                  onTap: _sharing ? null : _handleSharePoster,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    decoration: BoxDecoration(
                      color: AppTheme.labelPrimary,
                      borderRadius: BorderRadius.circular(100),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _sharing ? 'Preparing…' : 'Share',
                      style: AppTheme.headline.copyWith(
                        fontSize: 15,
                        color: AppTheme.systemBackground,
                      ),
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

class _PosterThemePill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _PosterThemePill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? AppTheme.labelPrimary : Colors.transparent,
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          label,
          style: AppTheme.caption1.copyWith(
            fontFamily: selected ? AppTheme.headingFont : AppTheme.bodyFont,
            fontWeight: selected ? FontWeight.w500 : FontWeight.w400,
            color:
                selected ? AppTheme.systemBackground : AppTheme.labelSecondary,
          ),
        ),
      ),
    );
  }
}
