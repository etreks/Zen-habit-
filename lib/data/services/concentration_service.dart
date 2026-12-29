import 'dart:math' as math;

import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/database/app_database.dart';

enum FocusState { empty, particle, wave }

/// Daily concentration metrics reflecting asymmetric focus ("Obsession") vs
/// scattered effort across chats (particle vs wave).
class DailyConcentrationSnapshot {
  final int todayTotalMinutes;
  final int dailyTargetMinutes;
  final String? obsessionHabitId;
  final String? obsessionHabitName;
  final int obsessionMinutes;
  final double obsessionShare; // 0.0..1.0
  final int longestObsessionStretchMinutes;
  final int deepBlocksCount; // >= 45m blocks today across obsession (or all)
  final FocusState focusState;

  const DailyConcentrationSnapshot({
    required this.todayTotalMinutes,
    required this.dailyTargetMinutes,
    required this.obsessionHabitId,
    required this.obsessionHabitName,
    required this.obsessionMinutes,
    required this.obsessionShare,
    required this.longestObsessionStretchMinutes,
    required this.deepBlocksCount,
    required this.focusState,
  });

  double get targetProgress => dailyTargetMinutes <= 0
      ? 0.0
      : (todayTotalMinutes / dailyTargetMinutes).clamp(0.0, 1.0);

  bool get isTargetMet => todayTotalMinutes >= dailyTargetMinutes;
}

class ConcentrationService {
  static const int deepBlockThresholdMinutes = 45;
  static const double particleThresholdShare = 0.60;

  static Future<DailyConcentrationSnapshot> computeToday(
    AppDatabase db, {
    DateTime? now,
  }) async {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayKey = HabitDateUtils.toLocalDateKey(localNow);
    final dailyTarget = await db.getDailyZenTargetMinutes();
    final starredId = await db.getObsessionHabitId();

    final topHabits = (await db.getTopLevelHabits())
        .where((h) => h.type == 'timed')
        .toList();
    final habitById = {for (final h in topHabits) h.id: h};

    final minutesByHabit = <String, int>{};
    final sessionsByHabit = <String, List<Session>>{};
    int totalTodayMinutes = 0;

    for (final habit in topHabits) {
      final sessions = await db.getSessionsForHabit(habit.id);
      final todaySessions = sessions
          .where((s) => s.localDate == todayKey && s.totalMinutes > 0)
          .toList();
      if (todaySessions.isEmpty) continue;
      final sum = todaySessions.fold<int>(0, (acc, s) => acc + s.totalMinutes);
      minutesByHabit[habit.id] = sum;
      sessionsByHabit[habit.id] = todaySessions;
      totalTodayMinutes += sum;
    }

    String? effectiveObsessionId =
        (starredId != null && habitById.containsKey(starredId))
            ? starredId
            : null;
    if (effectiveObsessionId == null && minutesByHabit.isNotEmpty) {
      effectiveObsessionId = minutesByHabit.entries
          .reduce((a, b) => b.value > a.value ? b : a)
          .key;
    }

    final obsessionMinutes = effectiveObsessionId != null
        ? (minutesByHabit[effectiveObsessionId] ?? 0)
        : 0;
    final obsessionShare = totalTodayMinutes > 0
        ? (obsessionMinutes / totalTodayMinutes).clamp(0.0, 1.0)
        : 0.0;

    final obsSessions = effectiveObsessionId != null
        ? (sessionsByHabit[effectiveObsessionId] ?? const <Session>[])
        : const <Session>[];
    int longestStretch = 0;
    int deepCount = 0;
    for (final s in obsSessions) {
      longestStretch = math.max(longestStretch, s.totalMinutes);
      if (s.totalMinutes >= deepBlockThresholdMinutes) deepCount++;
    }

    FocusState state;
    if (totalTodayMinutes <= 0) {
      state = FocusState.empty;
    } else if (obsessionShare >= particleThresholdShare) {
      state = FocusState.particle;
    } else {
      state = FocusState.wave;
    }

    return DailyConcentrationSnapshot(
      todayTotalMinutes: totalTodayMinutes,
      dailyTargetMinutes: dailyTarget,
      obsessionHabitId: starredId,
      obsessionHabitName: effectiveObsessionId != null
          ? habitById[effectiveObsessionId]?.name
          : null,
      obsessionMinutes: obsessionMinutes,
      obsessionShare: obsessionShare,
      longestObsessionStretchMinutes: longestStretch,
      deepBlocksCount: deepCount,
      focusState: state,
    );
  }
}
