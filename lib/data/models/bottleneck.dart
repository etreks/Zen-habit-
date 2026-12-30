import 'dart:convert';

import 'package:habit_chats/core/date_utils.dart';

/// A deadline milestone attached to a [BottleneckItem] with its own date,
/// single-line note, and completion state ("proof" of progress).
class BottleneckMilestone {
  final String id;
  final String dueDateKey; // yyyy-MM-dd
  final String note;
  final bool isCompleted;
  final int? completedAtMs;

  const BottleneckMilestone({
    required this.id,
    required this.dueDateKey,
    required this.note,
    this.isCompleted = false,
    this.completedAtMs,
  });

  BottleneckMilestone copyWith({
    String? dueDateKey,
    String? note,
    bool? isCompleted,
    int? completedAtMs,
    bool clearCompletedAt = false,
  }) {
    return BottleneckMilestone(
      id: id,
      dueDateKey: dueDateKey ?? this.dueDateKey,
      note: note ?? this.note,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtMs:
          clearCompletedAt ? null : (completedAtMs ?? this.completedAtMs),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dueDateKey': dueDateKey,
        'note': note,
        'isCompleted': isCompleted,
        if (completedAtMs != null) 'completedAtMs': completedAtMs,
      };

  factory BottleneckMilestone.fromJson(Map<String, dynamic> json) {
    return BottleneckMilestone(
      id: (json['id'] as String?) ?? '',
      dueDateKey: (json['dueDateKey'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      isCompleted: json['isCompleted'] == true,
      completedAtMs: (json['completedAtMs'] as num?)?.toInt(),
    );
  }

  int daysUntilDue({DateTime? now}) {
    final localNow = (now ?? DateTime.now()).toLocal();
    final todayUtc = DateTime.utc(localNow.year, localNow.month, localNow.day);
    try {
      final due = HabitDateUtils.parseLocalDateKey(dueDateKey);
      return DateTime.utc(due.year, due.month, due.day)
          .difference(todayUtc)
          .inDays;
    } catch (_) {
      return 9999;
    }
  }

  static String formatDaysLabel(int daysUntil) {
    if (daysUntil < 0) return 'Overdue ${daysUntil.abs()}d';
    if (daysUntil == 0) return 'Today';
    if (daysUntil == 1) return 'Tomorrow';
    return '${daysUntil}d';
  }
}

class BottleneckItem {
  final String id;
  final String habitId;
  final String title;
  final String solutionNotes;
  final List<String> photoPaths;
  final List<BottleneckMilestone> milestones;
  final bool isOvercome;
  final int createdAtMs;
  final int updatedAtMs;
  final int? overcomeAtMs;

  const BottleneckItem({
    required this.id,
    required this.habitId,
    required this.title,
    required this.solutionNotes,
    this.photoPaths = const [],
    this.milestones = const [],
    required this.isOvercome,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.overcomeAtMs,
  });

  /// Earliest uncompleted milestone ordered chronologically by [dueDateKey].
  BottleneckMilestone? get nextPendingMilestone {
    final pending = milestones
        .where((m) => !m.isCompleted && m.dueDateKey.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    return pending.isEmpty ? null : pending.first;
  }

  BottleneckItem copyWith({
    String? title,
    String? solutionNotes,
    List<String>? photoPaths,
    List<BottleneckMilestone>? milestones,
    bool? isOvercome,
    int? updatedAtMs,
    int? overcomeAtMs,
    bool clearOvercomeAt = false,
  }) {
    return BottleneckItem(
      id: id,
      habitId: habitId,
      title: title ?? this.title,
      solutionNotes: solutionNotes ?? this.solutionNotes,
      photoPaths: photoPaths ?? this.photoPaths,
      milestones: milestones ?? this.milestones,
      isOvercome: isOvercome ?? this.isOvercome,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      overcomeAtMs:
          clearOvercomeAt ? null : (overcomeAtMs ?? this.overcomeAtMs),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'habitId': habitId,
        'title': title,
        'solutionNotes': solutionNotes,
        if (photoPaths.isNotEmpty) 'photoPaths': photoPaths,
        if (milestones.isNotEmpty)
          'milestones': milestones.map((m) => m.toJson()).toList(),
        'isOvercome': isOvercome,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
        if (overcomeAtMs != null) 'overcomeAtMs': overcomeAtMs,
      };

  String toJsonString() => jsonEncode(toJson());

  factory BottleneckItem.fromJson(Map<String, dynamic> json) {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final rawPhotos = json['photoPaths'];
    final parsedPhotos = <String>[];
    if (rawPhotos is List) {
      for (final entry in rawPhotos) {
        if (entry is String && entry.trim().isNotEmpty) {
          parsedPhotos.add(entry.trim());
        }
      }
    }

    final rawMilestones = json['milestones'];
    final parsedMilestones = <BottleneckMilestone>[];
    if (rawMilestones is List) {
      for (final entry in rawMilestones) {
        if (entry is Map<String, dynamic>) {
          final m = BottleneckMilestone.fromJson(entry);
          if (m.id.isNotEmpty && m.dueDateKey.isNotEmpty) {
            parsedMilestones.add(m);
          }
        }
      }
      parsedMilestones.sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    }

    return BottleneckItem(
      id: (json['id'] as String?) ?? '',
      habitId: (json['habitId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      solutionNotes: (json['solutionNotes'] as String?) ?? '',
      photoPaths: parsedPhotos,
      milestones: parsedMilestones,
      isOvercome: json['isOvercome'] == true,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? nowMs,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? nowMs,
      overcomeAtMs: (json['overcomeAtMs'] as num?)?.toInt(),
    );
  }

  static BottleneckItem? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        final item = BottleneckItem.fromJson(decoded);
        if (item.id.isNotEmpty && item.habitId.isNotEmpty) {
          return item;
        }
      }
    } catch (_) {}
    return null;
  }

  static String formatDedicatedTime(int minutes) {
    if (minutes <= 0) return '0m';
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }
}
