import 'package:intl/intl.dart';

class HabitDateUtils {
  static String toLocalDateKey(DateTime dt) {
    final local = dt.toLocal();
    final y = local.year.toString().padLeft(4, '0');
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static DateTime parseLocalDateKey(String key) {
    final parts = key.split('-');
    if (parts.length != 3) {
      final now = DateTime.now();
      return DateTime.utc(now.year, now.month, now.day);
    }
    return DateTime.utc(
      int.parse(parts[0]),
      int.parse(parts[1]),
      int.parse(parts[2]),
    );
  }

  static String formatTimeShort(DateTime dt) {
    return DateFormat('HH:mm').format(dt.toLocal());
  }

  static String formatDayHeader(String localDateKey, {DateTime? now}) {
    final current = (now ?? DateTime.now()).toLocal();
    final todayKey = toLocalDateKey(current);
    final yesterdayKey = toLocalDateKey(
      DateTime(current.year, current.month, current.day - 1),
    );
    if (localDateKey == todayKey) return 'Today';
    if (localDateKey == yesterdayKey) return 'Yesterday';
    final parsed = parseLocalDateKey(localDateKey);
    return DateFormat('EEE, d MMM yyyy').format(parsed);
  }

  static int daysInMonth(int year, int month) {
    return DateTime.utc(year, month + 1, 0).day;
  }

  /// Returns the 7 localDate keys ('YYYY-MM-DD') for the current week (Mon..Sun)
  /// or ending at [referenceDate]'s week.
  static List<String> currentWeekDateKeys({DateTime? referenceDate}) {
    final local = (referenceDate ?? DateTime.now()).toLocal();
    final todayUtc = DateTime.utc(local.year, local.month, local.day);
    // Monday = 1 .. Sunday = 7
    final monday = todayUtc.subtract(Duration(days: todayUtc.weekday - 1));
    return List.generate(7, (i) {
      final d = monday.add(Duration(days: i));
      final y = d.year.toString().padLeft(4, '0');
      final m = d.month.toString().padLeft(2, '0');
      final day = d.day.toString().padLeft(2, '0');
      return '$y-$m-$day';
    });
  }

  static String weekdayShortLabel(String localDateKey) {
    final dt = parseLocalDateKey(localDateKey);
    const labels = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return labels[dt.weekday - 1];
  }

  static String formatWeekRange(List<String> weekKeys) {
    if (weekKeys.isEmpty) return '';
    final start = parseLocalDateKey(weekKeys.first);
    final end = parseLocalDateKey(weekKeys.last);
    if (start.year != end.year) {
      return '${DateFormat('MMM d, y').format(start)} – ${DateFormat('MMM d, y').format(end)}';
    }
    final startFmt = DateFormat('MMM d').format(start);
    final endFmt = start.month == end.month
        ? DateFormat('d').format(end)
        : DateFormat('MMM d').format(end);
    return '$startFmt – $endFmt';
  }

  /// Computes (currentStreak, longestStreak) from a set of 'YYYY-MM-DD' dates.
  static ({int currentStreak, int longestStreak}) computeStreaks(
    Set<String> showedUpDates, {
    DateTime? now,
  }) {
    if (showedUpDates.isEmpty) {
      return (currentStreak: 0, longestStreak: 0);
    }

    final sortedUtcDays = showedUpDates.map(parseLocalDateKey).toList()
      ..sort((a, b) => a.compareTo(b));

    int longest = 1;
    int currentRun = 1;
    for (int i = 1; i < sortedUtcDays.length; i++) {
      final diff = sortedUtcDays[i].difference(sortedUtcDays[i - 1]).inDays;
      if (diff == 1) {
        currentRun++;
        if (currentRun > longest) {
          longest = currentRun;
        }
      } else if (diff > 1) {
        currentRun = 1;
      }
    }

    final localNow = (now ?? DateTime.now()).toLocal();
    final todayUtc = DateTime.utc(localNow.year, localNow.month, localNow.day);
    final yesterdayUtc = todayUtc.subtract(const Duration(days: 1));

    String utcToKey(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    DateTime? cursor;
    if (showedUpDates.contains(utcToKey(todayUtc))) {
      cursor = todayUtc;
    } else if (showedUpDates.contains(utcToKey(yesterdayUtc))) {
      cursor = yesterdayUtc;
    }

    int activeStreak = 0;
    while (cursor != null && showedUpDates.contains(utcToKey(cursor))) {
      activeStreak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }

    return (currentStreak: activeStreak, longestStreak: longest);
  }
}
