import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Opens the Version 5 two-window floating blurred Wrap-Up presentation:
/// - Window 1 (top-pinned floating capsule): `<` · `Dec 21 — Dec 27` · `>` · `×`
/// - Window 2 (centered pure-white stat rectangle): one stat at a time with vertical snap scroll
/// - Tap anywhere on the blurred background -> opens full normal `WeeklyWrappedScreen`!
Future<void> showFloatingWrappedOverlay({
  required BuildContext context,
  required AppDatabase db,
  DateTime? referenceNow,
}) async {
  final openFull = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Wrap-Up',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 280),
    pageBuilder: (ctx, _, __) => _FloatingWrappedDialog(
      db: db,
      referenceNow: referenceNow,
    ),
    transitionBuilder: (ctx, anim, _, child) {
      final curved = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
          child: child,
        ),
      );
    },
  );
  if (openFull == true && context.mounted) {
    await Navigator.of(context).push(
      CupertinoPageRoute(
        builder: (_) => WeeklyWrappedScreen(
          db: db,
          referenceNow: referenceNow,
        ),
      ),
    );
  }
}

class _TodayZenInsight {
  final String dateLabel;
  final int totalMinutes;
  final int blockCount;
  final int targetMinutes;
  final String? topFocusLabel;
  final List<WrappedChatSlice> slices;

  const _TodayZenInsight({
    required this.dateLabel,
    required this.totalMinutes,
    required this.blockCount,
    required this.targetMinutes,
    this.topFocusLabel,
    this.slices = const [],
  });
}

Future<_TodayZenInsight> _loadTodayInsight(
  AppDatabase db,
  DateTime now,
) async {
  final todayKey = HabitDateUtils.toLocalDateKey(now);
  final habits = await db.getTopLevelHabits();
  final targetMinutes = await db.getDailyZenTargetMinutes();
  final nowMs = now.millisecondsSinceEpoch;

  int totalMinutes = 0;
  int blockCount = 0;
  final slices = <WrappedChatSlice>[];
  final titleMinutes = <String, int>{};

  for (final h in habits) {
    if (h.type != 'timed') continue;
    final sessions = await db.getSessionsForHabit(h.id);
    int chatMins = 0;
    for (final s in sessions) {
      if (s.localDate != todayKey) continue;
      final mins = (s.isStopwatch && s.status == 'running')
          ? math.max(s.totalMinutes, ((nowMs - s.startedAt) ~/ 60000))
          : s.totalMinutes;
      if (mins <= 0 && s.status != 'running') continue;
      chatMins += mins;
      blockCount++;
      final title = s.title.trim().isNotEmpty ? s.title.trim() : h.name;
      titleMinutes[title] = (titleMinutes[title] ?? 0) + math.max(1, mins);
    }
    if (chatMins > 0) {
      totalMinutes += chatMins;
      slices.add(
        WrappedChatSlice(
          habitId: h.id,
          name: h.name,
          color: GoogleCalendarColors.byId(h.calendarColorId).color,
          minutes: chatMins,
        ),
      );
    }
  }
  slices.sort((a, b) => b.minutes.compareTo(a.minutes));

  String? topLabel;
  if (titleMinutes.isNotEmpty) {
    final sorted = titleMinutes.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    topLabel = sorted.first.key;
  } else if (slices.isNotEmpty) {
    topLabel = slices.first.name;
  }

  return _TodayZenInsight(
    dateLabel: DateFormat('d MMMM, EEEE').format(now),
    totalMinutes: totalMinutes,
    blockCount: blockCount,
    targetMinutes: targetMinutes > 0 ? targetMinutes : 240,
    topFocusLabel: topLabel,
    slices: slices,
  );
}

Future<void> _exportAndShareInsightCard({
  required BuildContext context,
  required GlobalKey repaintKey,
  required String caption,
  required DateTime now,
}) async {
  try {
    final boundary =
        repaintKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 3.0);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    if (byteData == null) return;
    final bytes = byteData.buffer.asUint8List();
    final tempDir = await getTemporaryDirectory();
    final dateStamp = HabitDateUtils.toLocalDateKey(now);
    final file = File(p.join(tempDir.path, 'todays_zen_$dateStamp.png'));
    await file.writeAsBytes(bytes, flush: true);

    await Share.shareXFiles(
      [XFile(file.path, mimeType: 'image/png')],
      text: caption,
    );
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not export card right now.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
}

class _FloatingWrappedDialog extends StatefulWidget {
  final AppDatabase db;
  final DateTime? referenceNow;

  const _FloatingWrappedDialog({
    required this.db,
    this.referenceNow,
  });

  @override
  State<_FloatingWrappedDialog> createState() => _FloatingWrappedDialogState();
}

class _FloatingWrappedDialogState extends State<_FloatingWrappedDialog> {
  WeeklyWrappedHistory? _history;
  _TodayZenInsight? _todayInsight;
  int _selectedWeekIndex = 0;
  int _slideIndex = 0;
  bool _loading = true;
  bool _sharing = false;
  final PageController _pageCtrl = PageController();
  final GlobalKey _shareCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final now = widget.referenceNow ?? DateTime.now();
    final history = await WeeklyWrappedService.buildHistory(widget.db, now: now);
    final today = await _loadTodayInsight(widget.db, now);
    unawaited(
      WeeklyWrappedService.markWeekViewed(
        widget.db,
        history.latestCompletedWeekKey,
      ),
    );
    if (mounted) {
      setState(() {
        _history = history;
        _todayInsight = today;
        _selectedWeekIndex = history.weeks.isNotEmpty
            ? history.weeks.length - 1
            : 0;
        _loading = false;
      });
    }
  }

  void _stepWeek(int delta) {
    final h = _history;
    if (h == null || h.weeks.isEmpty) return;
    final next = (_selectedWeekIndex + delta).clamp(0, h.weeks.length - 1);
    if (next == _selectedWeekIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedWeekIndex = next);
  }

  void _jumpCurrentWeek() {
    final h = _history;
    if (h == null || h.weeks.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedWeekIndex = h.weeks.length - 1);
  }

  Future<void> _handleShare() async {
    if (_sharing) return;
    setState(() => _sharing = true);
    HapticFeedback.selectionClick();
    final now = widget.referenceNow ?? DateTime.now();
    final ins = _todayInsight;
    final caption = ins != null && ins.totalMinutes > 0
        ? "Today's Zen · ${WeeklyWrappedService.formatHHMM(ins.totalMinutes)} focused (${ins.dateLabel})"
        : "Today's Zen · ${ins?.dateLabel ?? ''}";
    await _exportAndShareInsightCard(
      context: context,
      repaintKey: _shareCardKey,
      caption: caption,
      now: now,
    );
    if (mounted) setState(() => _sharing = false);
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    final week = (history != null && history.weeks.isNotEmpty)
        ? history.weeks[_selectedWeekIndex]
        : null;
    final canPrev = _selectedWeekIndex > 0;
    final canNext =
        history != null && _selectedWeekIndex < history.weeks.length - 1;

    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        // Tap outside blurred space -> open full normal Wrap-Up view!
        onTap: () => Navigator.of(context).pop(true),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
          child: Container(
            color: Colors.white.withValues(alpha: 0.72),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
                child: Column(
                  children: [
                    // WINDOW 1: Top-pinned separated capsule `< Dec 21 — Dec 27 > ×`
                    GestureDetector(
                      onTap: () {}, // consume tap so it doesn't expand
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: const Color(0x1009090B),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 30,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _NavCircleBtn(
                              icon: CupertinoIcons.chevron_left,
                              enabled: canPrev,
                              onTap: canPrev ? () => _stepWeek(-1) : null,
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              onTap: _jumpCurrentWeek,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.pillFill,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  week?.rangeLabel.replaceAll('–', '—') ??
                                      'This week',
                                  style: AppTheme.body.copyWith(
                                    fontSize: 15,
                                    height: 1.0,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            _NavCircleBtn(
                              icon: CupertinoIcons.chevron_right,
                              enabled: canNext,
                              onTap: canNext ? () => _stepWeek(1) : null,
                            ),
                            const SizedBox(width: 8),
                            _NavCircleBtn(
                              key: const Key('wrapped_close_button'),
                              icon: CupertinoIcons.xmark,
                              enabled: true,
                              onTap: () => Navigator.of(context).pop(false),
                            ),
                          ],
                        ),
                      ),
                    ),

                    const Spacer(),

                    // WINDOW 2: Centered Pure-White Floating Stat Rectangle (1 stat at once!)
                    GestureDetector(
                      onTap: () {}, // keep taps inside card from dismissing
                      child: Container(
                        height: 356,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: const Color(0x1009090B),
                            width: 0.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.11),
                              blurRadius: 48,
                              offset: const Offset(0, 18),
                              spreadRadius: -10,
                            ),
                          ],
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: _loading || week == null || _todayInsight == null
                            ? const Center(
                                child: CupertinoActivityIndicator(radius: 13),
                              )
                            : Stack(
                                children: [
                                  PageView(
                                    controller: _pageCtrl,
                                    scrollDirection: Axis.vertical,
                                    physics: const BouncingScrollPhysics(),
                                    onPageChanged: (idx) =>
                                        setState(() => _slideIndex = idx),
                                    children: _buildSlides(
                                      week,
                                      _todayInsight!,
                                    ),
                                  ),
                                  if (_slideIndex < 4)
                                    Positioned(
                                      left: 0,
                                      right: 0,
                                      bottom: 14,
                                      child: Center(
                                        child: ChromaPillButton(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 13,
                                            vertical: 6,
                                          ),
                                          onTap: () {
                                            _pageCtrl.nextPage(
                                              duration: const Duration(
                                                milliseconds: 360,
                                              ),
                                              curve: Curves.easeOutCubic,
                                            );
                                          },
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Text(
                                                '↓',
                                                style: TextStyle(fontSize: 12),
                                              ),
                                              const SizedBox(width: 5),
                                              Text(
                                                'Scroll',
                                                style: AppTheme.buttonText
                                                    .copyWith(fontSize: 11.5),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                      ),
                    ),

                    const Spacer(flex: 2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildSlides(WrappedWeekReport week, _TodayZenInsight today) {
    return [
      // Slide 1: Shareable Insight (pure white, full-bleed export with zero corner bleed!)
      Padding(
        padding: const EdgeInsets.fromLTRB(22, 22, 22, 48),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _V5ShareableInsightCard(
              repaintKey: _shareCardKey,
              week: week,
              today: today,
              compact: true,
            ),
            const SizedBox(height: 16),
            ChromaPillButton(
              key: const Key('wrapped_share_today_button'),
              minHeight: 42,
              onTap: _sharing ? null : _handleShare,
              child: _sharing
                  ? const SizedBox(
                      width: 15,
                      height: 15,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: Color(0xFF09090B),
                      ),
                    )
                  : const Text('Share card'),
            ),
          ],
        ),
      ),

      // Slide 2: Weekly Total
      Padding(
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 48),
        child: _WeeklyTotalSlide(week: week),
      ),

      // Slide 3: 7-Day Rhythm
      Padding(
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 48),
        child: _SevenDayRhythmSlide(week: week),
      ),

      // Slide 4: Time by Chat
      Padding(
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 48),
        child: _TimeByChatSlide(week: week, today: today),
      ),

      // Slide 5: Top Bottlenecks
      Padding(
        padding: const EdgeInsets.fromLTRB(26, 26, 26, 26),
        child: _TopBottlenecksSlide(week: week),
      ),
    ];
  }
}

/// Full Normal Weekly Wrap-Up Page (opened when user taps blurred outside space).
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
  WeeklyWrappedHistory? _history;
  _TodayZenInsight? _todayInsight;
  bool _loading = true;
  bool _sharingToday = false;
  int _selectedWeekIndex = 0;
  final GlobalKey _todayShareCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final now = widget.referenceNow ?? DateTime.now();
    final history = await WeeklyWrappedService.buildHistory(widget.db, now: now);
    final todayInsight = await _loadTodayInsight(widget.db, now);
    unawaited(
      WeeklyWrappedService.markWeekViewed(
        widget.db,
        history.latestCompletedWeekKey,
      ),
    );
    if (mounted) {
      setState(() {
        _history = history;
        _todayInsight = todayInsight;
        _selectedWeekIndex = history.weeks.isNotEmpty
            ? history.weeks.length - 1
            : 0;
        _loading = false;
      });
    }
  }

  void _selectWeek(int index) {
    final history = _history;
    if (history == null || history.weeks.isEmpty) return;
    final clamped = index.clamp(0, history.weeks.length - 1);
    if (clamped == _selectedWeekIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedWeekIndex = clamped);
  }

  Future<void> _shareTodayZenCard() async {
    if (_sharingToday) return;
    setState(() => _sharingToday = true);
    HapticFeedback.selectionClick();
    final now = widget.referenceNow ?? DateTime.now();
    final ins = _todayInsight;
    final caption = ins != null && ins.totalMinutes > 0
        ? "Today's Zen · ${WeeklyWrappedService.formatHHMM(ins.totalMinutes)} focused (${ins.dateLabel})"
        : "Today's Zen · ${ins?.dateLabel ?? ''}";
    await _exportAndShareInsightCard(
      context: context,
      repaintKey: _todayShareCardKey,
      caption: caption,
      now: now,
    );
    if (mounted) setState(() => _sharingToday = false);
  }

  @override
  Widget build(BuildContext context) {
    final history = _history;
    final week = (history != null && history.weeks.isNotEmpty)
        ? history.weeks[_selectedWeekIndex]
        : null;
    final canPrev = _selectedWeekIndex > 0;
    final canNext =
        history != null && _selectedWeekIndex < history.weeks.length - 1;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Clean Galerie Chroma Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  children: [
                    ChromaPillButton(
                      key: const Key('wrapped_close_button'),
                      iconOnly: true,
                      onTap: () => Navigator.of(context).maybePop(),
                      child: const Icon(CupertinoIcons.chevron_back, size: 17),
                    ),
                    Expanded(
                      child: Text(
                        'WRAP-UP',
                        textAlign: TextAlign.center,
                        style: AppTheme.kicker.copyWith(
                          fontSize: 11,
                          letterSpacing: 1.4,
                        ),
                      ),
                    ),
                    const SizedBox(width: 38),
                  ],
                ),
              ),
              Expanded(
                child: _loading || history == null || week == null
                    ? const Center(child: CupertinoActivityIndicator(radius: 13))
                    : SingleChildScrollView(
                        key: const Key('wrapped_scroll_view'),
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(24, 8, 24, 52),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 3-Button Week Navigation `< Dec 21 — Dec 27 >`
                            Center(
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _NavCircleBtn(
                                    icon: CupertinoIcons.chevron_left,
                                    enabled: canPrev,
                                    onTap: canPrev
                                        ? () => _selectWeek(_selectedWeekIndex - 1)
                                        : null,
                                  ),
                                  const SizedBox(width: 8),
                                  GestureDetector(
                                    onTap: () =>
                                        _selectWeek(history.weeks.length - 1),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 18,
                                        vertical: 9,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.pillFill,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        week.rangeLabel.replaceAll('–', '—'),
                                        style: AppTheme.body.copyWith(
                                          fontSize: 15.5,
                                          height: 1.0,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _NavCircleBtn(
                                    icon: CupertinoIcons.chevron_right,
                                    enabled: canNext,
                                    onTap: canNext
                                        ? () => _selectWeek(_selectedWeekIndex + 1)
                                        : null,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 22),

                            if (_todayInsight != null) ...[
                              _NormalStatCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    _V5ShareableInsightCard(
                                      repaintKey: _todayShareCardKey,
                                      week: week,
                                      today: _todayInsight!,
                                      compact: false,
                                    ),
                                    const SizedBox(height: 16),
                                    ChromaPillButton(
                                      key: const Key('wrapped_share_today_button'),
                                      minHeight: 44,
                                      onTap: _sharingToday
                                          ? null
                                          : _shareTodayZenCard,
                                      child: _sharingToday
                                          ? const SizedBox(
                                              width: 15,
                                              height: 15,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 1.8,
                                                color: Color(0xFF09090B),
                                              ),
                                            )
                                          : const Text('Share card'),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            _NormalStatCard(
                              child: _WeeklyTotalSlide(week: week),
                            ),
                            const SizedBox(height: 16),

                            _NormalStatCard(
                              child: _SevenDayRhythmSlide(week: week),
                            ),
                            const SizedBox(height: 16),

                            if (_todayInsight != null) ...[
                              _NormalStatCard(
                                child: _TimeByChatSlide(
                                  week: week,
                                  today: _todayInsight!,
                                ),
                              ),
                              const SizedBox(height: 16),
                            ],

                            _NormalStatCard(
                              child: _TopBottlenecksSlide(week: week),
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
  }
}

class _NavCircleBtn extends StatelessWidget {
  final IconData icon;
  final bool enabled;
  final VoidCallback? onTap;

  const _NavCircleBtn({
    super.key,
    required this.icon,
    required this.enabled,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: enabled ? onTap : null,
      child: Opacity(
        opacity: enabled ? 1.0 : 0.30,
        child: Container(
          width: 34,
          height: 34,
          decoration: const BoxDecoration(
            color: AppTheme.pillFill,
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 15, color: const Color(0xFF09090B)),
        ),
      ),
    );
  }
}

class _NormalStatCard extends StatelessWidget {
  final Widget child;
  const _NormalStatCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0x1209090B), width: 0.8),
      ),
      child: child,
    );
  }
}

/// Shareable Insight Card — BUG #1 FIXED!
/// `ClipRRect` stays OUTSIDE `RepaintBoundary`, and the `RepaintBoundary` child is
/// a 100% opaque, full-bleed `#FFFFFF` square-cornered canvas so exported PNGs
/// NEVER show white/transparent corner triangles on WhatsApp, Instagram, or Gallery!
class _V5ShareableInsightCard extends StatelessWidget {
  final GlobalKey repaintKey;
  final WrappedWeekReport week;
  final _TodayZenInsight today;
  final bool compact;

  const _V5ShareableInsightCard({
    required this.repaintKey,
    required this.week,
    required this.today,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    final isCurrent = week.isCurrentWeek;
    final slices = isCurrent ? today.slices : week.chatBreakdown;
    final heroMins = isCurrent ? today.totalMinutes : week.totalMinutes;
    final dateStr = isCurrent
        ? today.dateLabel.toUpperCase()
        : week.rangeLabel.replaceAll('–', '—').toUpperCase();
    final deepest = isCurrent ? today.topFocusLabel : week.topBottleneck?.title;

    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: RepaintBoundary(
        key: repaintKey,
        child: Container(
          // Full-bleed solid #FFFFFF with NO rounded clipping inside RepaintBoundary!
          color: const Color(0xFFFFFFFF),
          padding: EdgeInsets.fromLTRB(
            compact ? 14 : 20,
            compact ? 14 : 20,
            compact ? 14 : 20,
            compact ? 14 : 20,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  ColorFiltered(
                    colorFilter: const ColorFilter.mode(
                      Color(0xFF09090B),
                      BlendMode.srcIn,
                    ),
                    child: Image.asset(
                      'assets/images/zen_wordmark.png',
                      height: 15,
                      fit: BoxFit.contain,
                    ),
                  ),
                  Flexible(
                    child: Text(
                      dateStr,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: AppTheme.kicker.copyWith(fontSize: 9.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: compact ? 98 : 112,
                    height: compact ? 98 : 112,
                    child: CustomPaint(
                      painter: _V5ConcentricRingsPainter(
                        slices: slices,
                        totalMinutes: heroMins,
                        targetMinutes: isCurrent
                            ? today.targetMinutes
                            : math.max(240, today.targetMinutes * 7),
                      ),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          isCurrent ? 'FOCUSED TODAY' : 'WEEK TOTAL',
                          style: AppTheme.kicker.copyWith(fontSize: 9.5),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          WeeklyWrappedService.formatHHMM(heroMins),
                          key: const Key('today_zen_share_hours'),
                          style: AppTheme.largeTitle.copyWith(
                            fontSize: compact ? 27 : 30,
                            height: 1.05,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        if (deepest != null && deepest.trim().isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            'DEEPEST',
                            style: AppTheme.kicker.copyWith(fontSize: 9.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            deepest,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.body.copyWith(
                              fontSize: 14.5,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
              if (!compact && slices.isNotEmpty) ...[
                const SizedBox(height: 18),
                Wrap(
                  spacing: 14,
                  runSpacing: 6,
                  children: [
                    for (final sl in slices.take(4))
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: sl.color,
                              borderRadius: BorderRadius.circular(1),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${sl.name} · ${WeeklyWrappedService.formatCompact(sl.minutes)}',
                            style: AppTheme.buttonText.copyWith(
                              fontSize: 12,
                              color: AppTheme.labelSecondary,
                              fontFeatures: const [FontFeature.tabularFigures()],
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _V5ConcentricRingsPainter extends CustomPainter {
  final List<WrappedChatSlice> slices;
  final int totalMinutes;
  final int targetMinutes;

  const _V5ConcentricRingsPainter({
    required this.slices,
    required this.totalMinutes,
    required this.targetMinutes,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final maxR = (math.min(size.width, size.height) / 2) - 5;
    final strokeW = 5.5;
    final gap = 11.5;

    final trackPaint = Paint()
      ..color = const Color(0xFFEFEFF1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeW;

    final rings = slices.take(3).toList();
    if (rings.isEmpty) {
      canvas.drawCircle(center, maxR, trackPaint);
      return;
    }

    final denom = math.max(1, targetMinutes);
    for (int i = 0; i < rings.length; i++) {
      final r = maxR - (i * gap);
      if (r <= 6) break;
      canvas.drawCircle(center, r, trackPaint);
      final frac = (rings[i].minutes / denom).clamp(0.08, 1.0);
      final arcPaint = Paint()
        ..color = rings[i].color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r),
        -math.pi / 2,
        2 * math.pi * frac,
        false,
        arcPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _V5ConcentricRingsPainter oldDelegate) =>
      oldDelegate.totalMinutes != totalMinutes ||
      oldDelegate.slices.length != slices.length;
}

class _WeeklyTotalSlide extends StatelessWidget {
  final WrappedWeekReport week;
  const _WeeklyTotalSlide({required this.week});

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          week.isCurrentWeek ? 'THIS WEEK' : 'WEEK ${week.weekNumber}',
          style: AppTheme.kicker,
        ),
        const SizedBox(height: 10),
        Text(
          WeeklyWrappedService.formatCompact(week.totalMinutes),
          style: AppTheme.largeTitle.copyWith(
            fontSize: 52,
            height: 0.98,
            letterSpacing: -1.4,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('DAILY AVG', style: AppTheme.kicker.copyWith(fontSize: 9.5)),
                const SizedBox(height: 4),
                Text(
                  WeeklyWrappedService.formatCompact(week.dailyAvgMinutes.round()),
                  style: AppTheme.title3.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 34),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ACTIVE DAYS', style: AppTheme.kicker.copyWith(fontSize: 9.5)),
                const SizedBox(height: 4),
                Text(
                  '${week.activeDaysCount} / 7',
                  style: AppTheme.title3.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _SevenDayRhythmSlide extends StatelessWidget {
  final WrappedWeekReport week;
  const _SevenDayRhythmSlide({required this.week});

  @override
  Widget build(BuildContext context) {
    final maxMin = week.dailyBars.fold<int>(
      60,
      (m, d) => d.totalMinutes > m ? d.totalMinutes : m,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('7-DAY RHYTHM', style: AppTheme.kicker),
            Text(
              'AVG · ${WeeklyWrappedService.formatCompact(week.dailyAvgMinutes.round()).toUpperCase()}',
              style: AppTheme.kicker.copyWith(fontSize: 9.5),
            ),
          ],
        ),
        const SizedBox(height: 22),
        SizedBox(
          height: 136,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (int i = 0; i < week.dailyBars.length; i++) ...[
                if (i > 0) const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: FractionallySizedBox(
                            heightFactor: (week.dailyBars[i].totalMinutes / maxMin)
                                .clamp(0.08, 1.0),
                            widthFactor: 1.0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: week.dailyBars[i].isToday ||
                                        (!week.isCurrentWeek && i == 6)
                                    ? const Color(0xFF09090B)
                                    : const Color(0xFFEFEFF1),
                                borderRadius: BorderRadius.circular(3),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        week.dailyBars[i].shortDay,
                        style: AppTheme.kicker.copyWith(fontSize: 9.5),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _TimeByChatSlide extends StatelessWidget {
  final WrappedWeekReport week;
  final _TodayZenInsight today;

  const _TimeByChatSlide({required this.week, required this.today});

  @override
  Widget build(BuildContext context) {
    final slices = week.chatBreakdown;
    final maxMin = slices.fold<int>(30, (m, s) => s.minutes > m ? s.minutes : m);

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          week.isCurrentWeek ? 'THIS WEEK BY CHAT' : 'WEEK ${week.weekNumber} BY CHAT',
          style: AppTheme.kicker,
        ),
        const SizedBox(height: 16),
        if (slices.isEmpty)
          Text('No focus logged yet.', style: AppTheme.subheadline)
        else
          for (final sl in slices.take(5)) ...[
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: sl.color,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    sl.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.body.copyWith(fontSize: 14.5),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  WeeklyWrappedService.formatCompact(sl.minutes),
                  style: AppTheme.buttonText.copyWith(
                    fontSize: 12,
                    color: AppTheme.labelSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: Container(
                height: 3,
                color: const Color(0xFFF2F2F4),
                alignment: Alignment.centerLeft,
                child: FractionallySizedBox(
                  widthFactor: (sl.minutes / maxMin).clamp(0.04, 1.0),
                  child: Container(color: sl.color),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }
}

class _TopBottlenecksSlide extends StatelessWidget {
  final WrappedWeekReport week;
  const _TopBottlenecksSlide({required this.week});

  @override
  Widget build(BuildContext context) {
    final top = week.topBottleneck;
    final breakdown = week.obsessionReport?.bottleneckBreakdown ?? const [];

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('TOP BOTTLENECKS', style: AppTheme.kicker),
        const SizedBox(height: 16),
        if (top == null)
          Text('No bottlenecks focused this week.', style: AppTheme.subheadline)
        else ...[
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(
                  color: top.color,
                  borderRadius: BorderRadius.circular(1),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  top.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body.copyWith(fontSize: 16),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                WeeklyWrappedService.formatCompact(top.minutes),
                style: AppTheme.buttonText.copyWith(
                  fontSize: 12.5,
                  color: AppTheme.labelSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          for (final item in breakdown
              .where((b) => b.title != top.title)
              .take(3)) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: week.obsessionReport?.color ?? top.color,
                    borderRadius: BorderRadius.circular(1),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.body.copyWith(fontSize: 15),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  WeeklyWrappedService.formatCompact(item.minutes),
                  style: AppTheme.buttonText.copyWith(
                    fontSize: 12.5,
                    color: AppTheme.labelSecondary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
