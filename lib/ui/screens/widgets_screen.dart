import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/weekly_wrapped_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

/// Dedicated Widgets Gallery screen opened from Settings -> Widgets.
/// Mobile widgets pin directly onto the Android OS Home Screen via
/// `AppWidgetManager.requestPinAppWidget()` (completely disconnected from Desktop Web!).
class WidgetsScreen extends StatefulWidget {
  final AppDatabase db;

  const WidgetsScreen({super.key, required this.db});

  @override
  State<WidgetsScreen> createState() => _WidgetsScreenState();
}

class _WidgetsScreenState extends State<WidgetsScreen> {
  List<UpcomingMilestoneEntry> _deadlines = const [];
  List<Habit> _habits = const [];
  int _todayMinutes = 0;
  String? _armedWidgetType;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final today = await widget.db.getTodayMilestones();
    final upcoming = await widget.db.getUpcomingMilestones();
    final habits = await widget.db.getTopLevelHabits();
    int totalToday = 0;
    final todayKey = DateTime.now().toIso8601String().substring(0, 10);
    for (final h in habits.where((x) => x.type == 'timed')) {
      final sessions = await widget.db.getSessionsForHabit(h.id);
      for (final s in sessions) {
        if (s.localDate == todayKey) totalToday += s.totalMinutes;
      }
    }
    if (mounted) {
      setState(() {
        _deadlines = today.isNotEmpty ? today : upcoming;
        _habits = habits;
        _todayMinutes = totalToday;
        _loading = false;
      });
    }
  }

  Future<void> _pinWidget(String type, String label) async {
    HapticFeedback.mediumImpact();
    setState(() => _armedWidgetType = null);
    await ZenWidgetService.syncFromDatabase(widget.db);
    final ok = await ZenWidgetService.requestPinWidget(type);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Confirm adding "$label" to your phone home screen.'
              : 'Long-press your phone home screen -> Widgets -> Zen to add "$label".',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topHabit = _habits.firstOrNull;
    final topCol = topHabit != null
        ? GoogleCalendarColors.byId(topHabit.calendarColorId)
        : GoogleCalendarColors.v5Palette.first;
    final nextDl = _deadlines.firstOrNull;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
                child: Row(
                  children: [
                    ChromaPillButton(
                      iconOnly: true,
                      onTap: () => Navigator.of(context).pop(),
                      child: const Icon(CupertinoIcons.chevron_back, size: 17),
                    ),
                    Expanded(
                      child: Text(
                        'Widgets',
                        textAlign: TextAlign.center,
                        style: AppTheme.navTitle,
                      ),
                    ),
                    const SizedBox(width: 38),
                  ],
                ),
              ),
              Expanded(
                child: _loading
                    ? const Center(child: CupertinoActivityIndicator(radius: 13))
                    : ListView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(24, 10, 24, 48),
                        children: [
                          Text(
                            'TAP ANY WIDGET TO PIN TO YOUR PHONE HOME SCREEN',
                            style: AppTheme.kicker.copyWith(fontSize: 10),
                          ),
                          const SizedBox(height: 18),

                          // 1. Auto-Translating Deadline Cards Widget (exact sharp 2px stack design!)
                          _ArmableWidgetTile(
                            armed: _armedWidgetType == 'deadline-deck',
                            onSelect: () => setState(
                              () => _armedWidgetType =
                                  _armedWidgetType == 'deadline-deck'
                                      ? null
                                      : 'deadline-deck',
                            ),
                            onPin: () => _pinWidget(
                              'deadline-deck',
                              'Deadline Cards',
                            ),
                            borderRadius: 4,
                            padding: EdgeInsets.zero,
                            backgroundColor: Colors.transparent,
                            child: IgnorePointer(
                              child: ChromaDeadlineDeck(
                                entries: _deadlines,
                                autoCycleInterval: const Duration(
                                  milliseconds: 3400,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 2. Today's Hours + Next Deadline (2-column row)
                          Row(
                            children: [
                              Expanded(
                                child: _ArmableWidgetTile(
                                  armed: _armedWidgetType == 'today-hours',
                                  onSelect: () => setState(
                                    () => _armedWidgetType =
                                        _armedWidgetType == 'today-hours'
                                            ? null
                                            : 'today-hours',
                                  ),
                                  onPin: () => _pinWidget(
                                    'today-hours',
                                    'Today Hours',
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text('TODAY', style: AppTheme.kicker),
                                      const SizedBox(height: 18),
                                      Text(
                                        WeeklyWrappedService.formatHHMM(
                                          _todayMinutes,
                                        ).replaceAll(' hr', ''),
                                        style: AppTheme.largeTitle.copyWith(
                                          fontSize: 30,
                                          height: 1.0,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        'ALL CHATS',
                                        style: AppTheme.kicker
                                            .copyWith(fontSize: 9.5),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: _ArmableWidgetTile(
                                  armed: _armedWidgetType == 'next-deadline',
                                  onSelect: () => setState(
                                    () => _armedWidgetType =
                                        _armedWidgetType == 'next-deadline'
                                            ? null
                                            : 'next-deadline',
                                  ),
                                  onPin: () => _pinWidget(
                                    'next-deadline',
                                    'Next Deadline',
                                  ),
                                  backgroundColor: nextDl != null
                                      ? GoogleCalendarColors.byId(
                                          nextDl.habit.calendarColorId,
                                        ).color
                                      : topCol.color,
                                  child: Builder(
                                    builder: (_) {
                                      final bg = nextDl != null
                                          ? GoogleCalendarColors.byId(
                                              nextDl.habit.calendarColorId,
                                            ).color
                                          : topCol.color;
                                      final ink =
                                          GoogleCalendarColors.inkFor(bg);
                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            nextDl != null
                                                ? formatCompactDayMonth(
                                                    nextDl.milestone.dueDateKey,
                                                  )
                                                : 'DEADLINES',
                                            style: AppTheme.kicker.copyWith(
                                              color:
                                                  ink.withValues(alpha: 0.72),
                                            ),
                                          ),
                                          const SizedBox(height: 14),
                                          Text(
                                            nextDl?.milestone.displayLabel ??
                                                'No deadlines',
                                            maxLines: 3,
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTheme.body.copyWith(
                                              fontSize: 16,
                                              height: 1.22,
                                              color: ink,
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
                          const SizedBox(height: 14),

                          // 3. Quick Focus Timer Widget
                          _ArmableWidgetTile(
                            armed: _armedWidgetType == 'quick-focus',
                            onSelect: () => setState(
                              () => _armedWidgetType =
                                  _armedWidgetType == 'quick-focus'
                                      ? null
                                      : 'quick-focus',
                            ),
                            onPin: () => _pinWidget(
                              'quick-focus',
                              'Quick Focus',
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        (topHabit?.name ?? 'ZEN').toUpperCase(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.kicker,
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        'Start focus block',
                                        style: AppTheme.title3,
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  width: 38,
                                  height: 38,
                                  decoration: BoxDecoration(
                                    color: topCol.color,
                                    borderRadius: BorderRadius.circular(2),
                                  ),
                                  alignment: Alignment.center,
                                  child: Icon(
                                    CupertinoIcons.play_fill,
                                    size: 14,
                                    color: topCol.ink,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          // 4. Chats Overview Widget
                          _ArmableWidgetTile(
                            armed: _armedWidgetType == 'chats-grid',
                            onSelect: () => setState(
                              () => _armedWidgetType =
                                  _armedWidgetType == 'chats-grid'
                                      ? null
                                      : 'chats-grid',
                            ),
                            onPin: () => _pinWidget(
                              'chats-grid',
                              'Chats Grid',
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('CHATS TODAY', style: AppTheme.kicker),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    for (final h in _habits.take(4))
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: GoogleCalendarColors.byId(
                                                h.calendarColorId,
                                              ).color,
                                              borderRadius:
                                                  BorderRadius.circular(1),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Text(
                                            h.name,
                                            style: AppTheme.body
                                                .copyWith(fontSize: 14),
                                          ),
                                        ],
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ArmableWidgetTile extends StatelessWidget {
  final bool armed;
  final VoidCallback onSelect;
  final VoidCallback onPin;
  final Widget child;
  final Color? backgroundColor;
  final double borderRadius;
  final EdgeInsetsGeometry padding;

  const _ArmableWidgetTile({
    required this.armed,
    required this.onSelect,
    required this.onPin,
    required this.child,
    this.backgroundColor,
    this.borderRadius = 18,
    this.padding = const EdgeInsets.all(18),
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onSelect,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Stack(
          children: [
            Container(
              width: double.infinity,
              padding: padding,
              decoration: BoxDecoration(
                color: backgroundColor ?? AppTheme.pillFill,
                borderRadius: BorderRadius.circular(borderRadius),
              ),
              child: child,
            ),
            if (armed)
              Positioned.fill(
                child: BackdropFilter(
                  filter: ui.ImageFilter.blur(sigmaX: 4, sigmaY: 4),
                  child: Container(
                    color: Colors.white.withValues(alpha: 0.56),
                    alignment: Alignment.center,
                    child: ZenPressable(
                      onTap: onPin,
                      pressedScale: 0.92,
                      child: Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: const Color(0xFF09090B),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.22),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Icon(
                          CupertinoIcons.add,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
