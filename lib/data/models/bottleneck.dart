import 'dart:convert';

class BottleneckItem {
  final String id;
  final String habitId;
  final String title;
  final String solutionNotes;
  final List<String> photoPaths;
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
    required this.isOvercome,
    required this.createdAtMs,
    required this.updatedAtMs,
    this.overcomeAtMs,
  });

  BottleneckItem copyWith({
    String? title,
    String? solutionNotes,
    List<String>? photoPaths,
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

    return BottleneckItem(
      id: (json['id'] as String?) ?? '',
      habitId: (json['habitId'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      solutionNotes: (json['solutionNotes'] as String?) ?? '',
      photoPaths: parsedPhotos,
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
