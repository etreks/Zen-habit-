import 'dart:convert';

class SeedHabitSpec {
  final String id;
  final String? parentId;
  final String name;
  final String type; // 'timed' or 'counted'
  final String purpose;
  final int goal;
  final String goalUnit;
  final String defaultSessionTitle;
  final String calendarColorId;
  final List<int> presets; // -1 represents Stopwatch
  final bool isGroup;
  final int sortOrder;

  const SeedHabitSpec({
    required this.id,
    this.parentId,
    required this.name,
    required this.type,
    required this.purpose,
    required this.goal,
    required this.goalUnit,
    required this.defaultSessionTitle,
    required this.calendarColorId,
    required this.presets,
    required this.isGroup,
    required this.sortOrder,
  });

  String get presetsJson => jsonEncode(presets);
}

enum ChatTimerStyle {
  flexible, // 10, 20, 30, 40m + Stopwatch
  deep, // 25, 45, 60, 90m + Stopwatch
  fixed, // Single fixed block matching daily goal
}

class DefaultHabits {
  static const String deepWorkId = 'deep_work';
  static const String workoutId = 'workout';
  static const String readingId = 'reading';
  static const String buildId = 'build';

  static const int stopwatchPresetValue = -1;

  static const List<int> flexiblePresets = [
    10,
    20,
    30,
    40,
    stopwatchPresetValue,
  ];

  static const List<int> deepPresets = [
    25,
    45,
    60,
    90,
    stopwatchPresetValue,
  ];

  static List<int> presetsForStyle(ChatTimerStyle style, {required int goal}) {
    switch (style) {
      case ChatTimerStyle.flexible:
        return flexiblePresets;
      case ChatTimerStyle.deep:
        return deepPresets;
      case ChatTimerStyle.fixed:
        return [goal.clamp(5, 360)];
    }
  }

  static ChatTimerStyle detectTimerStyle(List<int> presets) {
    if (presets.length == 1 && presets.first > 0) {
      return ChatTimerStyle.fixed;
    }
    if (presets.contains(45) || presets.contains(90)) {
      return ChatTimerStyle.deep;
    }
    return ChatTimerStyle.flexible;
  }

  static bool isSingleFixedBlock(List<int> presets) {
    return presets.length == 1 && presets.first > 0;
  }

  static List<int> decodePresets(String presetsJson) {
    try {
      final raw = jsonDecode(presetsJson) as List<dynamic>;
      final parsed = raw.map((e) => (e as num).toInt()).toList();
      return parsed.isEmpty ? flexiblePresets : parsed;
    } catch (_) {
      return flexiblePresets;
    }
  }

  static const List<SeedHabitSpec> initialHabits = [
    SeedHabitSpec(
      id: deepWorkId,
      parentId: null,
      name: 'Deep Work',
      type: 'timed',
      purpose: 'Focus in deliberate blocks without distraction.',
      goal: 60,
      goalUnit: 'min',
      defaultSessionTitle: 'Deep Work',
      calendarColorId: '9', // Blueberry
      presets: flexiblePresets,
      isGroup: false,
      sortOrder: 1,
    ),
    SeedHabitSpec(
      id: workoutId,
      parentId: null,
      name: 'Workout',
      type: 'timed',
      purpose: 'Show up daily and move with intention.',
      goal: 60,
      goalUnit: 'min',
      defaultSessionTitle: 'Workout',
      calendarColorId: '10', // Basil
      presets: [15, 30, 45, 60, stopwatchPresetValue],
      isGroup: false,
      sortOrder: 2,
    ),
    SeedHabitSpec(
      id: buildId,
      parentId: null,
      name: 'Build',
      type: 'timed',
      purpose: 'Create, design, and make things worth being proud of.',
      goal: 60,
      goalUnit: 'min',
      defaultSessionTitle: 'Build',
      calendarColorId: '3', // Grape
      presets: flexiblePresets,
      isGroup: false,
      sortOrder: 3,
    ),
    SeedHabitSpec(
      id: readingId,
      parentId: null,
      name: 'Reading',
      type: 'timed',
      purpose: 'Read steadily every day at a calm pace.',
      goal: 30,
      goalUnit: 'min',
      defaultSessionTitle: 'Reading',
      calendarColorId: '5', // Banana
      presets: flexiblePresets,
      isGroup: false,
      sortOrder: 4,
    ),
  ];
}
