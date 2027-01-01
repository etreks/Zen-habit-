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
  final int? updatedAtMs;
  final String? completedBy;

  const BottleneckMilestone({
    required this.id,
    required this.dueDateKey,
    required this.note,
    this.isCompleted = false,
    this.completedAtMs,
    this.updatedAtMs,
    this.completedBy,
  });

  BottleneckMilestone copyWith({
    String? dueDateKey,
    String? note,
    bool? isCompleted,
    int? completedAtMs,
    int? updatedAtMs,
    String? completedBy,
    bool clearCompletedAt = false,
  }) {
    return BottleneckMilestone(
      id: id,
      dueDateKey: dueDateKey ?? this.dueDateKey,
      note: note ?? this.note,
      isCompleted: isCompleted ?? this.isCompleted,
      completedAtMs:
          clearCompletedAt ? null : (completedAtMs ?? this.completedAtMs),
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      completedBy: clearCompletedAt ? null : (completedBy ?? this.completedBy),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'dueDateKey': dueDateKey,
        'note': note,
        'isCompleted': isCompleted,
        if (completedAtMs != null) 'completedAtMs': completedAtMs,
        if (updatedAtMs != null) 'updatedAtMs': updatedAtMs,
        if (completedBy != null && completedBy!.isNotEmpty)
          'completedBy': completedBy,
      };

  factory BottleneckMilestone.fromJson(Map<String, dynamic> json) {
    return BottleneckMilestone(
      id: (json['id'] as String?) ?? '',
      dueDateKey: (json['dueDateKey'] as String?) ?? '',
      note: (json['note'] as String?) ?? '',
      isCompleted: json['isCompleted'] == true,
      completedAtMs: (json['completedAtMs'] as num?)?.toInt(),
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt(),
      completedBy: json['completedBy'] as String?,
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
  final List<String> deletedMilestoneIds;
  final bool isOvercome;
  final bool isArchived;
  final int createdAtMs;
  final int updatedAtMs;
  final int? titleUpdatedAtMs;
  final int? notesUpdatedAtMs;
  final int? photosUpdatedAtMs;
  final int? statusUpdatedAtMs;
  final int? overcomeAtMs;
  final int? archivedAtMs;
  final String? lastEditedBy;
  final int? lastEditedAtMs;

  const BottleneckItem({
    required this.id,
    required this.habitId,
    required this.title,
    required this.solutionNotes,
    this.photoPaths = const [],
    this.milestones = const [],
    this.deletedMilestoneIds = const [],
    required this.isOvercome,
    this.isArchived = false,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.titleUpdatedAtMs,
    this.notesUpdatedAtMs,
    this.photosUpdatedAtMs,
    this.statusUpdatedAtMs,
    this.overcomeAtMs,
    this.archivedAtMs,
    this.lastEditedBy,
    this.lastEditedAtMs,
  });

  /// True when the bottleneck is active (neither overcome nor archived).
  bool get isActive => !isOvercome && !isArchived;

  /// Earliest uncompleted milestone ordered chronologically by [dueDateKey].
  BottleneckMilestone? get nextPendingMilestone {
    final pending = milestones
        .where((m) => !m.isCompleted && m.dueDateKey.trim().isNotEmpty)
        .toList()
      ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    return pending.isEmpty ? null : pending.first;
  }

  BottleneckItem copyWith({
    String? habitId,
    String? title,
    String? solutionNotes,
    List<String>? photoPaths,
    List<BottleneckMilestone>? milestones,
    List<String>? deletedMilestoneIds,
    bool? isOvercome,
    bool? isArchived,
    int? updatedAtMs,
    int? titleUpdatedAtMs,
    int? notesUpdatedAtMs,
    int? photosUpdatedAtMs,
    int? statusUpdatedAtMs,
    int? overcomeAtMs,
    int? archivedAtMs,
    String? lastEditedBy,
    int? lastEditedAtMs,
    bool clearOvercomeAt = false,
    bool clearArchivedAt = false,
  }) {
    return BottleneckItem(
      id: id,
      habitId: habitId ?? this.habitId,
      title: title ?? this.title,
      solutionNotes: solutionNotes ?? this.solutionNotes,
      photoPaths: photoPaths ?? this.photoPaths,
      milestones: milestones ?? this.milestones,
      deletedMilestoneIds: deletedMilestoneIds ?? this.deletedMilestoneIds,
      isOvercome: isOvercome ?? this.isOvercome,
      isArchived: isArchived ?? this.isArchived,
      createdAtMs: createdAtMs,
      updatedAtMs: updatedAtMs ?? this.updatedAtMs,
      titleUpdatedAtMs: titleUpdatedAtMs ?? this.titleUpdatedAtMs,
      notesUpdatedAtMs: notesUpdatedAtMs ?? this.notesUpdatedAtMs,
      photosUpdatedAtMs: photosUpdatedAtMs ?? this.photosUpdatedAtMs,
      statusUpdatedAtMs: statusUpdatedAtMs ?? this.statusUpdatedAtMs,
      overcomeAtMs:
          clearOvercomeAt ? null : (overcomeAtMs ?? this.overcomeAtMs),
      archivedAtMs:
          clearArchivedAt ? null : (archivedAtMs ?? this.archivedAtMs),
      lastEditedBy: lastEditedBy ?? this.lastEditedBy,
      lastEditedAtMs: lastEditedAtMs ?? this.lastEditedAtMs,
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
        if (deletedMilestoneIds.isNotEmpty)
          'deletedMilestoneIds': deletedMilestoneIds,
        'isOvercome': isOvercome,
        if (isArchived) 'isArchived': true,
        'createdAtMs': createdAtMs,
        'updatedAtMs': updatedAtMs,
        if (titleUpdatedAtMs != null) 'titleUpdatedAtMs': titleUpdatedAtMs,
        if (notesUpdatedAtMs != null) 'notesUpdatedAtMs': notesUpdatedAtMs,
        if (photosUpdatedAtMs != null) 'photosUpdatedAtMs': photosUpdatedAtMs,
        if (statusUpdatedAtMs != null) 'statusUpdatedAtMs': statusUpdatedAtMs,
        if (overcomeAtMs != null) 'overcomeAtMs': overcomeAtMs,
        if (archivedAtMs != null) 'archivedAtMs': archivedAtMs,
        if (lastEditedBy != null && lastEditedBy!.isNotEmpty)
          'lastEditedBy': lastEditedBy,
        if (lastEditedAtMs != null) 'lastEditedAtMs': lastEditedAtMs,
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

    final rawDeletedMs = json['deletedMilestoneIds'];
    final parsedDeletedMs = rawDeletedMs is List
        ? rawDeletedMs
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList()
        : const <String>[];

    return BottleneckItem(
      id: (json['id'] as String?) ?? '',
      habitId: (json['habitId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      solutionNotes: (json['solutionNotes'] as String?) ?? '',
      photoPaths: parsedPhotos,
      milestones: parsedMilestones,
      deletedMilestoneIds: parsedDeletedMs,
      isOvercome: json['isOvercome'] == true,
      isArchived: json['isArchived'] == true,
      createdAtMs: (json['createdAtMs'] as num?)?.toInt() ?? nowMs,
      updatedAtMs: (json['updatedAtMs'] as num?)?.toInt() ?? nowMs,
      titleUpdatedAtMs: (json['titleUpdatedAtMs'] as num?)?.toInt(),
      notesUpdatedAtMs: (json['notesUpdatedAtMs'] as num?)?.toInt(),
      photosUpdatedAtMs: (json['photosUpdatedAtMs'] as num?)?.toInt(),
      statusUpdatedAtMs: (json['statusUpdatedAtMs'] as num?)?.toInt(),
      overcomeAtMs: (json['overcomeAtMs'] as num?)?.toInt(),
      archivedAtMs: (json['archivedAtMs'] as num?)?.toInt(),
      lastEditedBy: json['lastEditedBy'] as String?,
      lastEditedAtMs: (json['lastEditedAtMs'] as num?)?.toInt(),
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

enum BottleneckCompletedKind {
  trackerNote,
  deadline,
}

/// An uneditable chronological entry shown in a Bottleneck page's "Completed" section.
/// Holds either a note logged in the Tracker under this bottleneck or a completed deadline.
class BottleneckCompletedEntry {
  final String id;
  final BottleneckCompletedKind kind;
  final String text;
  final int timestampMs;
  final int? durationMinutes;
  final String? dueDateKey;

  const BottleneckCompletedEntry({
    required this.id,
    required this.kind,
    required this.text,
    required this.timestampMs,
    this.durationMinutes,
    this.dueDateKey,
  });
}
