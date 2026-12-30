import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:intl/intl.dart';

class WrappedChatSlice {
  final String habitId;
  final String name;
  final Color color;
  final int minutes;

  const WrappedChatSlice({
    required this.habitId,
    required this.name,
    required this.color,
    required this.minutes,
  });
}

class WrappedDayBar {
  final String dateKey;
  final String shortDay; // M, T, W, T, F, S, S
  final String dayName; // Mon, Tue, ...
  final int totalMinutes;
  final bool isToday;
  final bool isFuture;
  final List<WrappedChatSlice> slices;

  const WrappedDayBar({
    required this.dateKey,
    required this.shortDay,
    required this.dayName,
    required this.totalMinutes,
    required this.isToday,
    required this.isFuture,
    required this.slices,
  });
}

class WrappedTopBottleneck {
  final String id;
  final String title;
  final String chatId;
  final String chatName;
  final Color color;
  final int minutes;
  final int sessionCount;
  final bool isGeneralSession;

  const WrappedTopBottleneck({
    required this.id,
    required this.title,
    required this.chatId,
    required this.chatName,
    required this.color,
    required this.minutes,
    required this.sessionCount,
    this.isGeneralSession = false,
  });
}

class WrappedHourSlot {
  final int hour; // 0..23
  final double avgMinutes;
  final int totalMinutes;
  final List<WrappedChatSlice> slices;

  const WrappedHourSlot({
    required this.hour,
    required this.avgMinutes,
    required this.totalMinutes,
    required this.slices,
  });
}

class WrappedDayPeriodAverage {
  final String id; // 'morning' | 'afternoon' | 'evening' | 'night'
  final String label;
  final String windowLabel;
  final double avgMinutes;
  final int totalMinutes;
  final String? topChatName;
  final Color? topChatColor;
  final List<WrappedChatSlice> slices;

  const WrappedDayPeriodAverage({
    required this.id,
    required this.label,
    required this.windowLabel,
    required this.avgMinutes,
    required this.totalMinutes,
    required this.topChatName,
    required this.topChatColor,
    required this.slices,
  });
}

class WrappedObsessionDissection {
  final String habitId;
  final String habitName;
  final Color color;
  final bool isStarredObsession;
  final int totalMinutes;
  final double concentrationShare; // 0.0..1.0 of weekly total
  final bool isParticleWeek; // concentrationShare >= 0.55
  final int longestSessionMinutes;
  final int deepBlocksCount; // sessions >= 45m
  final int completedMilestonesCount;
  final List<({String title, int minutes})> bottleneckBreakdown;
  final List<int> dailyMinutes; // 7 items Mon..Sun

  const WrappedObsessionDissection({
    required this.habitId,
    required this.habitName,
    required this.color,
    required this.isStarredObsession,
    required this.totalMinutes,
    required this.concentrationShare,
    required this.isParticleWeek,
    required this.longestSessionMinutes,
    required this.deepBlocksCount,
    required this.completedMilestonesCount,
    required this.bottleneckBreakdown,
    required this.dailyMinutes,
  });
}

class WrappedWeekReport {
  final int weekNumber; // 1-based from earliest tracked week
  final String weekStartKey; // Monday yyyy-MM-dd
  final String weekEndKey; // Sunday yyyy-MM-dd
  final String rangeLabel; // e.g. Dec 22 – Dec 28
  final String chipLabel; // e.g. This week, Last week, Dec 8
  final bool isCurrentWeek;
  final bool isCompletedWeek;
  final int elapsedDays; // 1..7
  final int activeDaysCount; // 0..7
  final int totalMinutes; // Weekly Zen Score in minutes
  final double dailyAvgMinutes;
  final int? deltaMinutesFromPrevWeek;
  final List<WrappedDayBar> dailyBars; // 7 items Mon..Sun
  final List<WrappedChatSlice> chatBreakdown;
  final WrappedTopBottleneck? topBottleneck; // #1 dedicated bottleneck of week
  final List<WrappedHourSlot> hourlyAverage; // 24 items 0..23
  final List<WrappedDayPeriodAverage> periodAverages; // 4 day periods
  final int? peakHour;
  final double peakHourAvgMinutes;
  final int? avgStartMinuteOfDay;
  final int? avgEndMinuteOfDay;
  final WrappedObsessionDissection? obsessionReport;

  const WrappedWeekReport({
    required this.weekNumber,
    required this.weekStartKey,
    required this.weekEndKey,
    required this.rangeLabel,
    required this.chipLabel,
    required this.isCurrentWeek,
    required this.isCompletedWeek,
    required this.elapsedDays,
    required this.activeDaysCount,
    required this.totalMinutes,
    required this.dailyAvgMinutes,
    required this.deltaMinutesFromPrevWeek,
    required this.dailyBars,
    required this.chatBreakdown,
    required this.topBottleneck,
    required this.hourlyAverage,
    required this.periodAverages,
    required this.peakHour,
    required this.peakHourAvgMinutes,
    required this.avgStartMinuteOfDay,
    required this.avgEndMinuteOfDay,
    this.obsessionReport,
  });

  bool get hasData => totalMinutes > 0;
}

class WeeklyWrappedHistory {
  final List<WrappedWeekReport> weeks; // Chronological: oldest -> current
  final int defaultSelectedIndex;
  final int allTimeTotalMinutes;
  final String latestCompletedWeekKey;

  const WeeklyWrappedHistory({
    required this.weeks,
    required this.defaultSelectedIndex,
    required this.allTimeTotalMinutes,
    required this.latestCompletedWeekKey,
  });

  bool get hasAnyData => allTimeTotalMinutes > 0;

  WrappedWeekReport get defaultWeek => weeks[defaultSelectedIndex];
}

class WeeklyWrappedService {
  static const String lastViewedWeekSettingKey = 'last_viewed_wrapped_week';

  static String formatHHMM(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final h = (safe ~/ 60).toString().padLeft(2, '0');
    final m = (safe % 60).toString().padLeft(2, '0');
    return '$h:$m hr';
  }

  static String formatCompact(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    if (safe == 0) return '0m';
    if (safe >= 60) {
      final h = safe ~/ 60;
      final m = safe % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${safe}m';
  }

  static String formatHourShort(int hour) {
    final h = hour % 24;
    if (h == 0) return '12 AM';
    if (h == 12) return '12 PM';
    return h < 12 ? '$h AM' : '${h - 12} PM';
  }

  static String formatMinuteOfDay(int minuteOfDay) {
    final clamped = minuteOfDay.clamp(0, 1439);
    final dt = DateTime(2026, 1, 1, clamped ~/ 60, clamped % 60);
    return DateFormat('h:mm a').format(dt);
  }

  static List<String> latestCompletedWeekKeys({DateTime? now}) {
    final local = (now ?? DateTime.now()).toLocal();
    final thisWeek = HabitDateUtils.currentWeekDateKeys(referenceDate: local);
    if (local.weekday == DateTime.sunday && local.hour >= 20) {
      return thisWeek;
    }
    final prevRef = DateTime(local.year, local.month, local.day - 7);
    return HabitDateUtils.currentWeekDateKeys(referenceDate: prevRef);
  }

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

  static DateTime _mondayOf(DateTime date) {
    final clean = DateTime(date.year, date.month, date.day);
    return DateTime(
      clean.year,
      clean.month,
      clean.day - (clean.weekday - DateTime.monday),
    );
  }

  static String _formatWeekRange(DateTime mon, DateTime sun) {
    if (mon.month == sun.month) {
      return '${DateFormat('MMM d').format(mon)} – ${DateFormat('d').format(sun)}';
    }
    return '${DateFormat('MMM d').format(mon)} – ${DateFormat('MMM d').format(sun)}';
  }

  static int _periodIndexForHour(int hour) {
    if (hour >= 5 && hour < 12) return 0; // Morning
    if (hour >= 12 && hour < 17) return 1; // Afternoon
    if (hour >= 17 && hour < 21) return 2; // Evening
    return 3; // Night
  }

  /// Builds complete week-by-week Zen Score reports from the earliest tracked
  /// week through the current week so the user can inspect each week's:
  /// 1) Total weekly Zen Score graph (Mon–Sun + chat composition),
  /// 2) #1 dedicated bottleneck of that week, and
  /// 3) Average day visualization (24h timeline + 4 day periods + active window).
  static Future<WeeklyWrappedHistory> buildHistory(
    AppDatabase db, {
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayKey = HabitDateUtils.toLocalDateKey(localNow);
    final currentMonday = _mondayOf(localNow);
    final lastMonday =
        DateTime(currentMonday.year, currentMonday.month, currentMonday.day - 7);
    final latestCompletedKey = latestCompletedWeekKeys(now: localNow).first;

    final topHabits = (await db.getTopLevelHabits())
        .where((h) => h.type == 'timed')
        .toList();
    final habitById = {for (final h in topHabits) h.id: h};
    final starredObsessionId = await db.getObsessionHabitId();

    final allSessions = <Session>[];
    final bottleneckById = <String, BottleneckItem>{};

    for (final habit in topHabits) {
      final sessions = await db.getSessionsForHabit(habit.id);
      for (final s in sessions) {
        if (s.totalMinutes > 0) allSessions.add(s);
      }
      final bns = await db.getBottlenecksForHabit(habit.id);
      for (final b in bns) {
        bottleneckById[b.id] = b;
      }
    }

    // Resolve session -> bottleneck links once
    final sessionBnId = <String, String>{};
    for (final s in allSessions) {
      final bnId = await db.getSessionBottleneckId(s.id);
      if (bnId != null && bnId.isNotEmpty) {
        sessionBnId[s.id] = bnId;
      }
    }

    final allTimeTotalMinutes = allSessions.fold<int>(
      0,
      (sum, s) => sum + s.totalMinutes,
    );

    // Determine earliest week Monday
    DateTime earliestMonday = currentMonday;
    for (final s in allSessions) {
      if (s.localDate.isEmpty) continue;
      try {
        final d = HabitDateUtils.parseLocalDateKey(s.localDate);
        final mon = _mondayOf(DateTime(d.year, d.month, d.day));
        if (mon.isBefore(earliestMonday)) earliestMonday = mon;
      } catch (_) {}
    }

    // Group sessions by their Monday date key
    final sessionsByWeekStart = <String, List<Session>>{};
    for (final s in allSessions) {
      if (s.localDate.isEmpty) continue;
      try {
        final d = HabitDateUtils.parseLocalDateKey(s.localDate);
        final mon = _mondayOf(DateTime(d.year, d.month, d.day));
        final monKey = HabitDateUtils.toLocalDateKey(mon);
        sessionsByWeekStart.putIfAbsent(monKey, () => <Session>[]).add(s);
      } catch (_) {}
    }

    const shortDays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    const dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const periodDefs = [
      (id: 'morning', label: 'Morning', window: '5 AM – 12 PM'),
      (id: 'afternoon', label: 'Afternoon', window: '12 PM – 5 PM'),
      (id: 'evening', label: 'Evening', window: '5 PM – 9 PM'),
      (id: 'night', label: 'Night', window: '9 PM – 5 AM'),
    ];

    final reports = <WrappedWeekReport>[];
    var cursor = earliestMonday;
    int weekNum = 1;
    int? prevWeekMinutes;

    while (!cursor.isAfter(currentMonday)) {
      final mon = cursor;
      final sun = DateTime(mon.year, mon.month, mon.day + 6);
      final weekStartKey = HabitDateUtils.toLocalDateKey(mon);
      final weekEndKey = HabitDateUtils.toLocalDateKey(sun);
      final isCurrentWeek =
          mon.year == currentMonday.year &&
          mon.month == currentMonday.month &&
          mon.day == currentMonday.day;
      final isLastWeek =
          mon.year == lastMonday.year &&
          mon.month == lastMonday.month &&
          mon.day == lastMonday.day;
      final isCompletedWeek =
          !isCurrentWeek ||
          (localNow.weekday == DateTime.sunday && localNow.hour >= 20);
      final elapsedDays = isCurrentWeek ? localNow.weekday : 7;

      final weekSessions = sessionsByWeekStart[weekStartKey] ?? const [];

      // 1. Daily Zen Score bars (Mon..Sun) with per-chat segments
      final dayMinutesByDate = <String, Map<String, int>>{};
      final chatMinutesInWeek = <String, int>{};
      final activeDayKeys = <String>{};

      for (final s in weekSessions) {
        activeDayKeys.add(s.localDate);
        final dayMap =
            dayMinutesByDate.putIfAbsent(s.localDate, () => <String, int>{});
        dayMap[s.habitId] = (dayMap[s.habitId] ?? 0) + s.totalMinutes;
        chatMinutesInWeek[s.habitId] =
            (chatMinutesInWeek[s.habitId] ?? 0) + s.totalMinutes;
      }

      final dailyBars = <WrappedDayBar>[];
      int weekTotalMinutes = 0;
      for (int i = 0; i < 7; i++) {
        final d = DateTime(mon.year, mon.month, mon.day + i);
        final dk = HabitDateUtils.toLocalDateKey(d);
        final byChat = dayMinutesByDate[dk] ?? const <String, int>{};
        final slices = byChat.entries
            .where((e) => e.value > 0)
            .map((e) {
              final h = habitById[e.key];
              return WrappedChatSlice(
                habitId: e.key,
                name: h?.name ?? e.key,
                color: GoogleCalendarColors.byId(h?.calendarColorId ?? '9')
                    .color,
                minutes: e.value,
              );
            })
            .toList()
          ..sort((a, b) => b.minutes.compareTo(a.minutes));
        final dayTotal = slices.fold<int>(0, (sum, sl) => sum + sl.minutes);
        weekTotalMinutes += dayTotal;
        dailyBars.add(
          WrappedDayBar(
            dateKey: dk,
            shortDay: shortDays[i],
            dayName: dayNames[i],
            totalMinutes: dayTotal,
            isToday: dk == todayKey,
            isFuture: isCurrentWeek && (i + 1) > localNow.weekday,
            slices: slices,
          ),
        );
      }

      final chatBreakdown = chatMinutesInWeek.entries
          .where((e) => e.value > 0)
          .map((e) {
            final h = habitById[e.key];
            return WrappedChatSlice(
              habitId: e.key,
              name: h?.name ?? e.key,
              color: GoogleCalendarColors.byId(h?.calendarColorId ?? '9').color,
              minutes: e.value,
            );
          })
          .toList()
        ..sort((a, b) => b.minutes.compareTo(a.minutes));

      // 2. #1 Dedicated Bottleneck of THAT week
      final bnMinutes = <String, int>{};
      final bnCounts = <String, int>{};
      final fallbackTitleMinutes = <String, int>{};
      final fallbackTitleCounts = <String, int>{};
      final fallbackTitleHabit = <String, String>{};

      for (final s in weekSessions) {
        final bnId = sessionBnId[s.id];
        if (bnId != null && bottleneckById.containsKey(bnId)) {
          bnMinutes[bnId] = (bnMinutes[bnId] ?? 0) + s.totalMinutes;
          bnCounts[bnId] = (bnCounts[bnId] ?? 0) + 1;
        } else {
          // Also match by exact title if bottleneck existed without link
          BottleneckItem? matchedBn;
          final normalized = s.title.trim().toLowerCase();
          for (final b in bottleneckById.values) {
            if (b.habitId == s.habitId &&
                b.title.trim().toLowerCase() == normalized) {
              matchedBn = b;
              break;
            }
          }
          if (matchedBn != null) {
            bnMinutes[matchedBn.id] =
                (bnMinutes[matchedBn.id] ?? 0) + s.totalMinutes;
            bnCounts[matchedBn.id] = (bnCounts[matchedBn.id] ?? 0) + 1;
          } else {
            final key = '${s.habitId}::${s.title.trim()}';
            fallbackTitleMinutes[key] =
                (fallbackTitleMinutes[key] ?? 0) + s.totalMinutes;
            fallbackTitleCounts[key] = (fallbackTitleCounts[key] ?? 0) + 1;
            fallbackTitleHabit[key] = s.habitId;
          }
        }
      }

      WrappedTopBottleneck? topBottleneck;
      if (bnMinutes.isNotEmpty) {
        final best = bnMinutes.entries.reduce(
          (a, b) => b.value > a.value ? b : a,
        );
        final bn = bottleneckById[best.key]!;
        final h = habitById[bn.habitId];
        topBottleneck = WrappedTopBottleneck(
          id: bn.id,
          title: bn.title,
          chatId: bn.habitId,
          chatName: h?.name ?? bn.habitId,
          color: GoogleCalendarColors.byId(h?.calendarColorId ?? '9').color,
          minutes: best.value,
          sessionCount: bnCounts[best.key] ?? 1,
          isGeneralSession: false,
        );
      } else if (fallbackTitleMinutes.isNotEmpty) {
        final best = fallbackTitleMinutes.entries.reduce(
          (a, b) => b.value > a.value ? b : a,
        );
        final hId = fallbackTitleHabit[best.key]!;
        final h = habitById[hId];
        final title = best.key.split('::').length > 1
            ? best.key.split('::').sublist(1).join('::')
            : (h?.name ?? 'Focus');
        topBottleneck = WrappedTopBottleneck(
          id: best.key,
          title: title,
          chatId: hId,
          chatName: h?.name ?? hId,
          color: GoogleCalendarColors.byId(h?.calendarColorId ?? '9').color,
          minutes: best.value,
          sessionCount: fallbackTitleCounts[best.key] ?? 1,
          isGeneralSession: true,
        );
      }

      // 3. Average Day of That Week (24 hourly bins + 4 day periods + start/end times)
      final hourChatMinutes = List.generate(24, (_) => <String, int>{});
      final periodChatMinutes = List.generate(4, (_) => <String, int>{});
      final dayEarliestStartMin = <String, int>{};
      final dayLatestEndMin = <String, int>{};

      for (final s in weekSessions) {
        final startLocal =
            DateTime.fromMillisecondsSinceEpoch(s.startedAt).toLocal();
        final durMins = math.min(s.totalMinutes, 720);
        if (durMins <= 0) continue;

        final startMinOfDay = startLocal.hour * 60 + startLocal.minute;
        final endMinOfDay = math.min(1439, startMinOfDay + durMins);
        final prevStart = dayEarliestStartMin[s.localDate];
        if (prevStart == null || startMinOfDay < prevStart) {
          dayEarliestStartMin[s.localDate] = startMinOfDay;
        }
        final prevEnd = dayLatestEndMin[s.localDate];
        if (prevEnd == null || endMinOfDay > prevEnd) {
          dayLatestEndMin[s.localDate] = endMinOfDay;
        }

        // Distribute session minutes accurately across hour boundaries
        var remaining = durMins;
        var cursorDt = startLocal;
        while (remaining > 0) {
          final h = cursorDt.hour;
          final minsLeftInHour = 60 - cursorDt.minute;
          final chunk = math.min(remaining, minsLeftInHour);
          hourChatMinutes[h][s.habitId] =
              (hourChatMinutes[h][s.habitId] ?? 0) + chunk;
          final pIdx = _periodIndexForHour(h);
          periodChatMinutes[pIdx][s.habitId] =
              (periodChatMinutes[pIdx][s.habitId] ?? 0) + chunk;
          remaining -= chunk;
          cursorDt = cursorDt.add(Duration(minutes: chunk));
        }
      }

      final divisor = math.max(1, elapsedDays);
      final hourlyAverage = <WrappedHourSlot>[];
      int? peakHour;
      double peakHourAvg = 0;

      for (int h = 0; h < 24; h++) {
        final map = hourChatMinutes[h];
        final slices = map.entries
            .where((e) => e.value > 0)
            .map((e) {
              final habit = habitById[e.key];
              return WrappedChatSlice(
                habitId: e.key,
                name: habit?.name ?? e.key,
                color: GoogleCalendarColors.byId(habit?.calendarColorId ?? '9')
                    .color,
                minutes: e.value,
              );
            })
            .toList()
          ..sort((a, b) => b.minutes.compareTo(a.minutes));
        final tot = slices.fold<int>(0, (sum, sl) => sum + sl.minutes);
        final avg = tot / divisor;
        if (avg > peakHourAvg) {
          peakHourAvg = avg;
          peakHour = h;
        }
        hourlyAverage.add(
          WrappedHourSlot(
            hour: h,
            avgMinutes: avg,
            totalMinutes: tot,
            slices: slices,
          ),
        );
      }

      final periodAverages = <WrappedDayPeriodAverage>[];
      for (int i = 0; i < 4; i++) {
        final def = periodDefs[i];
        final map = periodChatMinutes[i];
        final slices = map.entries
            .where((e) => e.value > 0)
            .map((e) {
              final habit = habitById[e.key];
              return WrappedChatSlice(
                habitId: e.key,
                name: habit?.name ?? e.key,
                color: GoogleCalendarColors.byId(habit?.calendarColorId ?? '9')
                    .color,
                minutes: e.value,
              );
            })
            .toList()
          ..sort((a, b) => b.minutes.compareTo(a.minutes));
        final tot = slices.fold<int>(0, (sum, sl) => sum + sl.minutes);
        periodAverages.add(
          WrappedDayPeriodAverage(
            id: def.id,
            label: def.label,
            windowLabel: def.window,
            avgMinutes: tot / divisor,
            totalMinutes: tot,
            topChatName: slices.isNotEmpty ? slices.first.name : null,
            topChatColor: slices.isNotEmpty ? slices.first.color : null,
            slices: slices,
          ),
        );
      }

      int? avgStartMin;
      int? avgEndMin;
      if (dayEarliestStartMin.isNotEmpty) {
        avgStartMin = (dayEarliestStartMin.values.reduce((a, b) => a + b) /
                dayEarliestStartMin.length)
            .round();
      }
      if (dayLatestEndMin.isNotEmpty) {
        avgEndMin = (dayLatestEndMin.values.reduce((a, b) => a + b) /
                dayLatestEndMin.length)
            .round();
      }

      final chipLabel = isCurrentWeek
          ? 'This week'
          : (isLastWeek ? 'Last week' : DateFormat('MMM d').format(mon));
      final deltaFromPrev =
          prevWeekMinutes != null && prevWeekMinutes > 0
              ? weekTotalMinutes - prevWeekMinutes
              : null;

      // 4. Obsession Dissection (starred Obsession chat if active that week, else #1 chat of that week)
      WrappedObsessionDissection? obsessionReport;
      String? obsHabitId;
      bool isStarred = false;
      final starredMinutesInWeek = starredObsessionId != null
          ? (chatMinutesInWeek[starredObsessionId] ?? 0)
          : 0;
      if (starredObsessionId != null &&
          habitById.containsKey(starredObsessionId) &&
          (starredMinutesInWeek > 0 || chatBreakdown.isEmpty)) {
        obsHabitId = starredObsessionId;
        isStarred = true;
      } else if (chatBreakdown.isNotEmpty) {
        obsHabitId = chatBreakdown.first.habitId;
      }
      if (obsHabitId != null) {
        final obsHabit = habitById[obsHabitId]!;
        final obsSessions =
            weekSessions.where((s) => s.habitId == obsHabitId).toList();
        final obsMinutes = obsSessions.fold<int>(
          0,
          (sum, s) => sum + s.totalMinutes,
        );
        final share = weekTotalMinutes > 0
            ? (obsMinutes / weekTotalMinutes).clamp(0.0, 1.0)
            : 0.0;
        int longest = 0;
        int deepCount = 0;
        final bnMins = <String, int>{};
        final dayMins = List<int>.filled(7, 0);
        for (final s in obsSessions) {
          if (s.totalMinutes > longest) longest = s.totalMinutes;
          if (s.totalMinutes >= 45) deepCount++;
          final bnId = sessionBnId[s.id];
          final label = (bnId != null && bottleneckById.containsKey(bnId))
              ? bottleneckById[bnId]!.title
              : s.title.trim();
          final key = label.isEmpty ? obsHabit.name : label;
          bnMins[key] = (bnMins[key] ?? 0) + s.totalMinutes;
          try {
            final d = HabitDateUtils.parseLocalDateKey(s.localDate);
            final monUtc = DateTime.utc(mon.year, mon.month, mon.day);
            final idx = d.difference(monUtc).inDays;
            if (idx >= 0 && idx < 7) dayMins[idx] += s.totalMinutes;
          } catch (_) {}
        }
        final bnSorted = bnMins.entries
            .map((e) => (title: e.key, minutes: e.value))
            .toList()
          ..sort((a, b) => b.minutes.compareTo(a.minutes));

        // Count milestones completed during this week inside the obsession chat
        final weekStartMs = mon.millisecondsSinceEpoch;
        final weekEndMs =
            DateTime(sun.year, sun.month, sun.day + 1).millisecondsSinceEpoch;
        int completedMilestones = 0;
        for (final b in bottleneckById.values) {
          if (b.habitId != obsHabitId) continue;
          for (final m in b.milestones) {
            final cm = m.completedAtMs;
            if (m.isCompleted &&
                cm != null &&
                cm >= weekStartMs &&
                cm < weekEndMs) {
              completedMilestones++;
            }
          }
        }

        obsessionReport = WrappedObsessionDissection(
          habitId: obsHabit.id,
          habitName: obsHabit.name,
          color: GoogleCalendarColors.byId(obsHabit.calendarColorId).color,
          isStarredObsession: isStarred,
          totalMinutes: obsMinutes,
          concentrationShare: share,
          isParticleWeek: share >= 0.55,
          longestSessionMinutes: longest,
          deepBlocksCount: deepCount,
          completedMilestonesCount: completedMilestones,
          bottleneckBreakdown: bnSorted,
          dailyMinutes: dayMins,
        );
      }

      reports.add(
        WrappedWeekReport(
          weekNumber: weekNum,
          weekStartKey: weekStartKey,
          weekEndKey: weekEndKey,
          rangeLabel: _formatWeekRange(mon, sun),
          chipLabel: chipLabel,
          isCurrentWeek: isCurrentWeek,
          isCompletedWeek: isCompletedWeek,
          elapsedDays: elapsedDays,
          activeDaysCount: activeDayKeys.length,
          totalMinutes: weekTotalMinutes,
          dailyAvgMinutes: weekTotalMinutes / divisor,
          deltaMinutesFromPrevWeek: deltaFromPrev,
          dailyBars: dailyBars,
          chatBreakdown: chatBreakdown,
          topBottleneck: topBottleneck,
          hourlyAverage: hourlyAverage,
          periodAverages: periodAverages,
          peakHour: peakHour,
          peakHourAvgMinutes: peakHourAvg,
          avgStartMinuteOfDay: avgStartMin,
          avgEndMinuteOfDay: avgEndMin,
          obsessionReport: obsessionReport,
        ),
      );

      prevWeekMinutes = weekTotalMinutes;
      cursor = DateTime(mon.year, mon.month, mon.day + 7);
      weekNum++;
    }

    // Default to current week if it has data; otherwise the latest week with data
    int defaultIdx = reports.length - 1;
    if (!reports[defaultIdx].hasData) {
      for (int i = reports.length - 1; i >= 0; i--) {
        if (reports[i].hasData) {
          defaultIdx = i;
          break;
        }
      }
    }

    return WeeklyWrappedHistory(
      weeks: reports,
      defaultSelectedIndex: defaultIdx,
      allTimeTotalMinutes: allTimeTotalMinutes,
      latestCompletedWeekKey: latestCompletedKey,
    );
  }
}
