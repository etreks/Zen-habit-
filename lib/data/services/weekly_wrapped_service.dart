import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:intl/intl.dart';

class WrappedChatRank {
  final String habitId;
  final String name;
  final String shortName;
  final Color color;
  final int allTimeMinutes;
  final int allTimeHours; // Strict integer hours
  final int weekMinutes;
  final int rankDelta; // > 0 moved up (▲), < 0 moved down (▼), 0 unchanged

  const WrappedChatRank({
    required this.habitId,
    required this.name,
    required this.shortName,
    required this.color,
    required this.allTimeMinutes,
    required this.allTimeHours,
    required this.weekMinutes,
    required this.rankDelta,
  });
}

class WrappedBottleneckItem {
  final String id;
  final String title;
  final String chatId;
  final String chatName;
  final Color color;
  final int minutes;
  final int hours;

  const WrappedBottleneckItem({
    required this.id,
    required this.title,
    required this.chatId,
    required this.chatName,
    required this.color,
    required this.minutes,
    required this.hours,
  });

  String get formattedDuration {
    if (minutes <= 0) return '0m';
    if (minutes < 60) return '${minutes}m';
    return '${hours}h';
  }
}

class WrappedRhythmPeriod {
  final String id; // 'morning' | 'afternoon' | 'evening' | 'night'
  final String label;
  final String windowLabel;
  final int minutes;
  final int percentage;

  const WrappedRhythmPeriod({
    required this.id,
    required this.label,
    required this.windowLabel,
    required this.minutes,
    required this.percentage,
  });
}

class WrappedDailyPoint {
  final String dateKey;
  final String dayLabel;
  final int incMinutes;
  final double incHours;
  final int cumHours;

  const WrappedDailyPoint({
    required this.dateKey,
    required this.dayLabel,
    required this.incMinutes,
    required this.incHours,
    required this.cumHours,
  });

  String get formattedInc {
    if (incMinutes <= 0) return '0h';
    if (incMinutes < 60) return '${incMinutes}m';
    final rounded = (incHours * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return '${rounded.round()}h';
    return '${rounded.toStringAsFixed(1)}h';
  }
}

class WrappedWeeklyPoint {
  final String weekStartKey;
  final String weekTag; // W1, W2, ...
  final String dateLabel;
  final int incMinutes;
  final double incHours;
  final int cumHours;
  final bool isCurrent;

  const WrappedWeeklyPoint({
    required this.weekStartKey,
    required this.weekTag,
    required this.dateLabel,
    required this.incMinutes,
    required this.incHours,
    required this.cumHours,
    required this.isCurrent,
  });

  String get formattedInc {
    if (incMinutes <= 0) return '0h';
    if (incMinutes < 60) return '${incMinutes}m';
    final rounded = (incHours * 10).round() / 10;
    if (rounded == rounded.roundToDouble()) return '${rounded.round()}h';
    return '${rounded.toStringAsFixed(1)}h';
  }
}

class WeeklyWrappedSnapshot {
  final String weekStartKey;
  final String weekRangeLabel;
  final bool isCompletedWeek;

  // Page 1: Consciousness (All-time)
  final int totalAccumulatedMinutes;
  final int totalAccumulatedHours;

  // Page 2: The Beginning
  final DateTime? earliestSessionAt;
  final String? firstBottleneckTitle;
  final String? firstBottleneckChatName;
  final Color? firstBottleneckColor;

  // Page 3: The Week
  final int weekTotalMinutes;
  final int weekTotalHours;

  // Page 4: Bottlenecks
  final int distinctBottlenecksCount;
  final List<WrappedBottleneckItem> topBottlenecks;

  // Page 5: Your Rhythm
  final List<WrappedRhythmPeriod> rhythmPeriods;
  final WrappedRhythmPeriod dominantRhythm;

  // Page 6: Top Things (strictly 4 chats, integer hours, rank triangles)
  final List<WrappedChatRank> rankedChats;

  // Page 7: Weekly Trajectory (Mon..Sun)
  final List<WrappedDailyPoint> weeklyDailyPoints;
  final int cumulativeBeforeWeekHours;

  // Page 8: All-Time Trajectory (Historical weekly)
  final List<WrappedWeeklyPoint> allTimeWeeklyPoints;

  const WeeklyWrappedSnapshot({
    required this.weekStartKey,
    required this.weekRangeLabel,
    required this.isCompletedWeek,
    required this.totalAccumulatedMinutes,
    required this.totalAccumulatedHours,
    required this.earliestSessionAt,
    required this.firstBottleneckTitle,
    required this.firstBottleneckChatName,
    required this.firstBottleneckColor,
    required this.weekTotalMinutes,
    required this.weekTotalHours,
    required this.distinctBottlenecksCount,
    required this.topBottlenecks,
    required this.rhythmPeriods,
    required this.dominantRhythm,
    required this.rankedChats,
    required this.weeklyDailyPoints,
    required this.cumulativeBeforeWeekHours,
    required this.allTimeWeeklyPoints,
  });

  bool get hasAnyData => totalAccumulatedMinutes > 0;
}

class WeeklyWrappedService {
  static const String lastViewedWeekSettingKey = 'last_viewed_wrapped_week';

  static int _toIntegerHours(int minutes) {
    if (minutes <= 0) return 0;
    return math.max(1, (minutes / 60.0).round());
  }

  static String _shortChatName(String fullName) {
    final trimmed = fullName.trim();
    if (trimmed.toLowerCase().startsWith('make beautiful')) return 'Make';
    if (trimmed.length <= 10) return trimmed;
    return trimmed.split(' ').first;
  }

  /// Determines the latest completed week that should appear at the end of each
  /// week (Sunday >= 20:00 promotes the just-ending week; Mon..Sun < 20:00 uses
  /// the just-finished prior week).
  static List<String> latestCompletedWeekKeys({DateTime? now}) {
    final local = (now ?? DateTime.now()).toLocal();
    final thisWeek = HabitDateUtils.currentWeekDateKeys(referenceDate: local);
    if (local.weekday == DateTime.sunday && local.hour >= 20) {
      return thisWeek;
    }
    final prevRef = DateTime(local.year, local.month, local.day)
        .subtract(const Duration(days: 7));
    return HabitDateUtils.currentWeekDateKeys(referenceDate: prevRef);
  }

  /// Returns true when a newly completed week has tracked data and has not yet
  /// been opened by the user — lighting up the subtle dot on the Home icon at
  /// the end of each week.
  static Future<bool> hasUnreadWeeklyUpdate(
    AppDatabase db, {
    DateTime? now,
  }) async {
    final completedKeys = latestCompletedWeekKeys(now: now);
    final completedWeekKey = completedKeys.first;
    final lastViewed = await db.getSetting(lastViewedWeekSettingKey);
    if (lastViewed == completedWeekKey) return false;

    final completedSet = completedKeys.toSet();
    final topHabits = await db.getTopLevelHabits();
    int minutesInCompletedWeek = 0;
    for (final habit in topHabits) {
      if (habit.type != 'timed') continue;
      final sessions = await db.getSessionsForHabit(habit.id);
      for (final s in sessions) {
        if (completedSet.contains(s.localDate) && s.totalMinutes > 0) {
          minutesInCompletedWeek += s.totalMinutes;
        }
      }
    }
    return minutesInCompletedWeek > 0;
  }

  static Future<void> markWeekViewed(AppDatabase db, String weekStartKey) {
    return db.setSetting(lastViewedWeekSettingKey, weekStartKey);
  }

  static Future<WeeklyWrappedSnapshot> buildSnapshot(
    AppDatabase db, {
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final topHabits = (await db.getTopLevelHabits())
        .where((h) => h.type == 'timed')
        .toList();
    final habitById = {for (final h in topHabits) h.id: h};

    // Load all sessions & bottlenecks across all timed chats
    final allSessions = <Session>[];
    final sessionsByHabit = <String, List<Session>>{};
    final allBottlenecks = <BottleneckItem>[];
    final bottleneckById = <String, BottleneckItem>{};

    for (final habit in topHabits) {
      final sessions = await db.getSessionsForHabit(habit.id);
      final validSessions = sessions.where((s) => s.totalMinutes > 0).toList();
      sessionsByHabit[habit.id] = validSessions;
      allSessions.addAll(validSessions);

      final bns = await db.getBottlenecksForHabit(habit.id);
      allBottlenecks.addAll(bns);
      for (final b in bns) {
        bottleneckById[b.id] = b;
      }
    }

    // Decide target week: prefer latest completed week (end-of-week update);
    // if user has zero sessions in that week (e.g. brand-new week 1), fall back
    // to current week so tapping the icon always shows their live progress.
    final completedKeys = latestCompletedWeekKeys(now: localNow);
    final thisWeekKeys = HabitDateUtils.currentWeekDateKeys(
      referenceDate: localNow,
    );
    final completedSet = completedKeys.toSet();
    final hasCompletedWeekData = allSessions.any(
      (s) => completedSet.contains(s.localDate),
    );
    final targetWeekKeys = hasCompletedWeekData ? completedKeys : thisWeekKeys;
    final targetWeekSet = targetWeekKeys.toSet();
    final targetStartKey = targetWeekKeys.first;
    final targetEndKey = targetWeekKeys.last;

    // Prior week keys (the week immediately before targetWeek)
    final targetStartUtc = HabitDateUtils.parseLocalDateKey(targetStartKey);
    final priorWeekRef = targetStartUtc.subtract(const Duration(days: 7));
    final priorWeekKeys = HabitDateUtils.currentWeekDateKeys(
      referenceDate: DateTime(
        priorWeekRef.year,
        priorWeekRef.month,
        priorWeekRef.day,
      ),
    );
    final priorWeekSet = priorWeekKeys.toSet();

    // Sessions up to the end of targetWeek (plus any sessions after if viewing completed week)
    final totalAllTimeMinutes = allSessions.fold<int>(
      0,
      (sum, s) => sum + s.totalMinutes,
    );
    final totalAccumulatedHours = _toIntegerHours(totalAllTimeMinutes);

    final targetWeekSessions = allSessions
        .where((s) => targetWeekSet.contains(s.localDate))
        .toList();
    final weekTotalMinutes = targetWeekSessions.fold<int>(
      0,
      (sum, s) => sum + s.totalMinutes,
    );
    final weekTotalHours = _toIntegerHours(weekTotalMinutes);

    // Page 2: The Beginning (earliest session + first bottleneck started)
    allSessions.sort((a, b) => a.startedAt.compareTo(b.startedAt));
    final earliestSession = allSessions.isNotEmpty ? allSessions.first : null;
    final earliestSessionAt = earliestSession != null
        ? DateTime.fromMillisecondsSinceEpoch(earliestSession.startedAt)
            .toLocal()
        : null;

    BottleneckItem? firstStartedBn;
    for (final s in allSessions) {
      final bnId = await db.getSessionBottleneckId(s.id);
      if (bnId != null && bottleneckById.containsKey(bnId)) {
        firstStartedBn = bottleneckById[bnId];
        break;
      }
    }
    allBottlenecks.sort((a, b) => a.createdAtMs.compareTo(b.createdAtMs));
    final firstBn =
        firstStartedBn ?? (allBottlenecks.isNotEmpty ? allBottlenecks.first : null);
    String? firstBottleneckTitle = firstBn?.title;
    String? firstBottleneckChatName;
    Color? firstBottleneckColor;
    if (firstBn != null) {
      final h = habitById[firstBn.habitId];
      firstBottleneckChatName = h?.name ?? firstBn.habitId;
      firstBottleneckColor =
          GoogleCalendarColors.byId(h?.calendarColorId ?? '7').color;
    } else if (earliestSession != null) {
      firstBottleneckTitle = earliestSession.title;
      final h = habitById[earliestSession.habitId];
      firstBottleneckChatName = h?.name ?? earliestSession.habitId;
      firstBottleneckColor =
          GoogleCalendarColors.byId(h?.calendarColorId ?? '7').color;
    }

    // Page 4: Bottlenecks (count + Top 5 by dedicated minutes)
    final allTimeMinutesByBn = <String, int>{};
    final weekMinutesByBn = <String, int>{};
    final touchedWeekBnIds = <String>{};
    final touchedAllTimeBnIds = <String>{};

    for (final s in allSessions) {
      final bnId = await db.getSessionBottleneckId(s.id);
      if (bnId == null || bnId.isEmpty) continue;
      if (!bottleneckById.containsKey(bnId)) continue;
      touchedAllTimeBnIds.add(bnId);
      allTimeMinutesByBn[bnId] =
          (allTimeMinutesByBn[bnId] ?? 0) + s.totalMinutes;
      if (targetWeekSet.contains(s.localDate)) {
        touchedWeekBnIds.add(bnId);
        weekMinutesByBn[bnId] = (weekMinutesByBn[bnId] ?? 0) + s.totalMinutes;
      }
    }

    final useWeekBnPool = touchedWeekBnIds.length >= 2;
    final bnScoreMap = useWeekBnPool ? weekMinutesByBn : allTimeMinutesByBn;
    final distinctBottlenecksCount = math.max(
      useWeekBnPool ? touchedWeekBnIds.length : touchedAllTimeBnIds.length,
      allBottlenecks.length,
    );

    final topBnEntries = allBottlenecks.map((b) {
      final mins = bnScoreMap[b.id] ?? allTimeMinutesByBn[b.id] ?? 0;
      final h = habitById[b.habitId];
      return WrappedBottleneckItem(
        id: b.id,
        title: b.title,
        chatId: b.habitId,
        chatName: h?.name ?? b.habitId,
        color: GoogleCalendarColors.byId(h?.calendarColorId ?? '7').color,
        minutes: mins,
        hours: _toIntegerHours(mins),
      );
    }).toList()
      ..sort((a, b) {
        final cmp = b.minutes.compareTo(a.minutes);
        if (cmp != 0) return cmp;
        return a.title.compareTo(b.title);
      });
    final topBottlenecks = topBnEntries.take(5).toList();

    // Page 5: Your Rhythm (Morning 5-12, Afternoon 12-17, Evening 17-21, Night 21-5)
    final rhythmPool =
        targetWeekSessions.isNotEmpty ? targetWeekSessions : allSessions;
    final periodMins = <String, int>{
      'morning': 0,
      'afternoon': 0,
      'evening': 0,
      'night': 0,
    };
    for (final s in rhythmPool) {
      final hour = DateTime.fromMillisecondsSinceEpoch(s.startedAt).toLocal().hour;
      if (hour >= 5 && hour < 12) {
        periodMins['morning'] = periodMins['morning']! + s.totalMinutes;
      } else if (hour >= 12 && hour < 17) {
        periodMins['afternoon'] = periodMins['afternoon']! + s.totalMinutes;
      } else if (hour >= 17 && hour < 21) {
        periodMins['evening'] = periodMins['evening']! + s.totalMinutes;
      } else {
        periodMins['night'] = periodMins['night']! + s.totalMinutes;
      }
    }
    final rhythmTotal =
        periodMins.values.fold<int>(0, (sum, m) => sum + m);
    int pctFor(String id) =>
        rhythmTotal <= 0 ? 0 : ((periodMins[id]! / rhythmTotal) * 100).round();

    final rhythmPeriods = [
      WrappedRhythmPeriod(
        id: 'morning',
        label: 'Morning',
        windowLabel: '5 AM – 12 PM',
        minutes: periodMins['morning']!,
        percentage: pctFor('morning'),
      ),
      WrappedRhythmPeriod(
        id: 'afternoon',
        label: 'Afternoon',
        windowLabel: '12 PM – 5 PM',
        minutes: periodMins['afternoon']!,
        percentage: pctFor('afternoon'),
      ),
      WrappedRhythmPeriod(
        id: 'evening',
        label: 'Evening',
        windowLabel: '5 PM – 9 PM',
        minutes: periodMins['evening']!,
        percentage: pctFor('evening'),
      ),
      WrappedRhythmPeriod(
        id: 'night',
        label: 'Night',
        windowLabel: '9 PM – 5 AM',
        minutes: periodMins['night']!,
        percentage: pctFor('night'),
      ),
    ];
    final dominantRhythm = rhythmPeriods.reduce(
      (a, b) => b.minutes > a.minutes ? b : a,
    );

    // Page 6: Ranked Chats (strictly 4 chats, integer hours, ▲/▼ rank movement)
    final allTimeByHabit = <String, int>{};
    final beforeWeekByHabit = <String, int>{};
    final targetWeekByHabit = <String, int>{};
    final priorWeekByHabit = <String, int>{};

    for (final h in topHabits) {
      final list = sessionsByHabit[h.id] ?? const [];
      allTimeByHabit[h.id] = list.fold<int>(0, (sum, s) => sum + s.totalMinutes);
      beforeWeekByHabit[h.id] = list
          .where((s) => s.localDate.compareTo(targetStartKey) < 0)
          .fold<int>(0, (sum, s) => sum + s.totalMinutes);
      targetWeekByHabit[h.id] = list
          .where((s) => targetWeekSet.contains(s.localDate))
          .fold<int>(0, (sum, s) => sum + s.totalMinutes);
      priorWeekByHabit[h.id] = list
          .where((s) => priorWeekSet.contains(s.localDate))
          .fold<int>(0, (sum, s) => sum + s.totalMinutes);
    }

    List<String> rankIds(Map<String, int> scoreMap) {
      final ids = topHabits.map((h) => h.id).toList();
      ids.sort((a, b) {
        final cmp = (scoreMap[b] ?? 0).compareTo(scoreMap[a] ?? 0);
        if (cmp != 0) return cmp;
        return a.compareTo(b);
      });
      return ids;
    }

    final currAllTimeOrder = rankIds(allTimeByHabit);
    final prevAllTimeOrder = rankIds(beforeWeekByHabit);
    final currWeekOrder = rankIds(targetWeekByHabit);
    final prevWeekOrder = rankIds(priorWeekByHabit);

    final hasHistoryBeforeWeek =
        beforeWeekByHabit.values.any((m) => m > 0);
    final hasPriorWeekHistory =
        priorWeekByHabit.values.any((m) => m > 0);

    bool anyAllTimeRankChanged = false;
    if (hasHistoryBeforeWeek) {
      for (int i = 0; i < currAllTimeOrder.length; i++) {
        if (currAllTimeOrder[i] != prevAllTimeOrder[i]) {
          anyAllTimeRankChanged = true;
          break;
        }
      }
    }

    final rankedChats = <WrappedChatRank>[];
    for (int i = 0; i < currAllTimeOrder.length; i++) {
      final id = currAllTimeOrder[i];
      final h = habitById[id]!;
      int delta = 0;
      if (anyAllTimeRankChanged) {
        final prevIdx = prevAllTimeOrder.indexOf(id);
        delta = prevIdx - i; // > 0 moved up
      } else if (hasPriorWeekHistory) {
        final prevWIdx = prevWeekOrder.indexOf(id);
        final currWIdx = currWeekOrder.indexOf(id);
        delta = prevWIdx - currWIdx;
      }

      rankedChats.add(
        WrappedChatRank(
          habitId: h.id,
          name: h.name,
          shortName: _shortChatName(h.name),
          color: GoogleCalendarColors.byId(h.calendarColorId).color,
          allTimeMinutes: allTimeByHabit[id] ?? 0,
          allTimeHours: _toIntegerHours(allTimeByHabit[id] ?? 0),
          weekMinutes: targetWeekByHabit[id] ?? 0,
          rankDelta: delta,
        ),
      );
    }

    // Page 7: Weekly Daily Trajectory (Mon..Sun, preserving daily ups & downs)
    final minutesBeforeTargetWeek = allSessions
        .where((s) => s.localDate.compareTo(targetStartKey) < 0)
        .fold<int>(0, (sum, s) => sum + s.totalMinutes);
    final cumulativeBeforeWeekHours = _toIntegerHours(minutesBeforeTargetWeek);

    final dailyMinutesMap = <String, int>{
      for (final k in targetWeekKeys) k: 0,
    };
    for (final s in targetWeekSessions) {
      dailyMinutesMap[s.localDate] =
          (dailyMinutesMap[s.localDate] ?? 0) + s.totalMinutes;
    }

    int runningWeekCumMinutes = minutesBeforeTargetWeek;
    final weeklyDailyPoints = <WrappedDailyPoint>[];
    for (final k in targetWeekKeys) {
      final inc = dailyMinutesMap[k] ?? 0;
      runningWeekCumMinutes += inc;
      weeklyDailyPoints.add(
        WrappedDailyPoint(
          dateKey: k,
          dayLabel: HabitDateUtils.weekdayShortLabel(k),
          incMinutes: inc,
          incHours: inc / 60.0,
          cumHours: _toIntegerHours(runningWeekCumMinutes),
        ),
      );
    }

    // Page 8: All-Time Weekly Trajectory (Week 1 through targetWeek)
    String mondayKeyForDateKey(String dateKey) {
      final dt = HabitDateUtils.parseLocalDateKey(dateKey);
      final monday = dt.subtract(Duration(days: dt.weekday - 1));
      final y = monday.year.toString().padLeft(4, '0');
      final m = monday.month.toString().padLeft(2, '0');
      final d = monday.day.toString().padLeft(2, '0');
      return '$y-$m-$d';
    }

    final minutesByWeekStart = <String, int>{};
    String earliestWeekStart = targetStartKey;
    for (final s in allSessions) {
      if (s.localDate.compareTo(targetEndKey) > 0) continue;
      final wk = mondayKeyForDateKey(s.localDate);
      minutesByWeekStart[wk] = (minutesByWeekStart[wk] ?? 0) + s.totalMinutes;
      if (wk.compareTo(earliestWeekStart) < 0) {
        earliestWeekStart = wk;
      }
    }

    final allTimeWeeklyPoints = <WrappedWeeklyPoint>[];
    DateTime cursorWeek = HabitDateUtils.parseLocalDateKey(earliestWeekStart);
    final endWeekUtc = HabitDateUtils.parseLocalDateKey(targetStartKey);
    int weekIndex = 1;
    int runningAllTimeMinutes = 0;

    while (!cursorWeek.isAfter(endWeekUtc)) {
      final wkKey =
          '${cursorWeek.year.toString().padLeft(4, '0')}-${cursorWeek.month.toString().padLeft(2, '0')}-${cursorWeek.day.toString().padLeft(2, '0')}';
      final inc = minutesByWeekStart[wkKey] ?? 0;
      runningAllTimeMinutes += inc;
      allTimeWeeklyPoints.add(
        WrappedWeeklyPoint(
          weekStartKey: wkKey,
          weekTag: 'W$weekIndex',
          dateLabel: DateFormat('MMM d').format(cursorWeek),
          incMinutes: inc,
          incHours: inc / 60.0,
          cumHours: _toIntegerHours(runningAllTimeMinutes),
          isCurrent: wkKey == targetStartKey,
        ),
      );
      cursorWeek = cursorWeek.add(const Duration(days: 7));
      weekIndex++;
    }

    return WeeklyWrappedSnapshot(
      weekStartKey: targetStartKey,
      weekRangeLabel: HabitDateUtils.formatWeekRange(targetWeekKeys),
      isCompletedWeek: hasCompletedWeekData,
      totalAccumulatedMinutes: totalAllTimeMinutes,
      totalAccumulatedHours: totalAccumulatedHours,
      earliestSessionAt: earliestSessionAt,
      firstBottleneckTitle: firstBottleneckTitle,
      firstBottleneckChatName: firstBottleneckChatName,
      firstBottleneckColor: firstBottleneckColor,
      weekTotalMinutes: weekTotalMinutes,
      weekTotalHours: weekTotalHours,
      distinctBottlenecksCount: distinctBottlenecksCount,
      topBottlenecks: topBottlenecks,
      rhythmPeriods: rhythmPeriods,
      dominantRhythm: dominantRhythm,
      rankedChats: rankedChats,
      weeklyDailyPoints: weeklyDailyPoints,
      cumulativeBeforeWeekHours: cumulativeBeforeWeekHours,
      allTimeWeeklyPoints: allTimeWeeklyPoints,
    );
  }
}
