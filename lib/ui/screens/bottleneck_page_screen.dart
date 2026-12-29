import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/bottleneck_media_service.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

class BottleneckPageResult {
  final String title;
  final String solutionNotes;
  final List<String> photoPaths;
  final List<BottleneckMilestone> milestones;
  final bool deleted;

  const BottleneckPageResult({
    this.title = '',
    this.solutionNotes = '',
    this.photoPaths = const [],
    this.milestones = const [],
    this.deleted = false,
  });
}

/// Full-page brutalistic, box-free Notion-like editor for a Bottleneck.
/// Supports:
/// - Large borderless title heading
/// - Seamless notes with `[ ] ` checklist insertion helper
/// - Multiple dated deadlines (milestones) with attached notes & completion ticks
/// - Optional photos & clean delete action
class BottleneckPageScreen extends StatefulWidget {
  final String habitName;
  final Color accentColor;
  final BottleneckItem? existing;

  const BottleneckPageScreen({
    super.key,
    required this.habitName,
    required this.accentColor,
    this.existing,
  });

  @override
  State<BottleneckPageScreen> createState() => _BottleneckPageScreenState();
}

class _BottleneckPageScreenState extends State<BottleneckPageScreen> {
  static const _uuid = Uuid();

  late final TextEditingController _titleCtrl;
  late final TextEditingController _notesCtrl;
  late final List<String> _photoPaths;
  late final List<BottleneckMilestone> _milestones;
  String? _error;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _notesCtrl =
        TextEditingController(text: widget.existing?.solutionNotes ?? '');
    _photoPaths = List<String>.from(widget.existing?.photoPaths ?? const []);
    _milestones =
        List<BottleneckMilestone>.from(widget.existing?.milestones ?? const [])
          ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _insertChecklistLine() {
    final text = _notesCtrl.text;
    final sel = _notesCtrl.selection;
    final insertAt = sel.isValid ? sel.start : text.length;
    final needsNewline = insertAt > 0 && text[insertAt - 1] != '\n';
    final prefix = needsNewline ? '\n[ ] ' : '[ ] ';
    final updated =
        text.substring(0, insertAt) + prefix + text.substring(insertAt);
    _notesCtrl.value = TextEditingValue(
      text: updated,
      selection: TextSelection.collapsed(offset: insertAt + prefix.length),
    );
    HapticFeedback.selectionClick();
  }

  Future<void> _addMilestone() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 3)),
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (ctx, child) {
        return Theme(
          data: AppTheme.currentTheme,
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;

    final noteCtrl = TextEditingController();
    final dateKey = HabitDateUtils.toLocalDateKey(picked);
    final formatted = DateFormat('MMM d').format(picked);

    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.secondarySystemBackground,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final bottom = MediaQuery.of(ctx).viewInsets.bottom;
        return Padding(
          padding: EdgeInsets.fromLTRB(22, 16, 22, 22 + bottom),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Deadline · $formatted',
                  style: AppBrand.isNow
                      ? AppTheme.editorialItalic.copyWith(fontSize: 22)
                      : AppTheme.title3,
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('milestone_note_input'),
                  controller: noteCtrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTheme.body,
                  decoration: const InputDecoration(
                    hintText: 'What counts as proof by this date?',
                  ),
                  onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
                ),
                const SizedBox(height: 14),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.of(ctx).pop(null),
                      child: Text(
                        'Cancel',
                        style: AppTheme.footnote
                            .copyWith(color: AppTheme.labelSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      key: const Key('milestone_confirm_button'),
                      onPressed: () =>
                          Navigator.of(ctx).pop(noteCtrl.text.trim()),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.labelPrimary,
                        foregroundColor: AppTheme.systemBackground,
                        shape: const StadiumBorder(),
                      ),
                      child: Text(
                        'Add',
                        style: AppTheme.headline.copyWith(
                          fontSize: 13.5,
                          color: AppTheme.systemBackground,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );

    if (note == null || !mounted) return;
    setState(() {
      _milestones.add(
        BottleneckMilestone(
          id: _uuid.v4(),
          dueDateKey: dateKey,
          note: note.isEmpty ? 'Checkpoint' : note,
        ),
      );
      _milestones.sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    });
  }

  Future<void> _pickPhoto() async {
    final paths = await BottleneckMediaService.pickAndPersistPhotos();
    if (paths.isNotEmpty && mounted) {
      setState(() => _photoPaths.addAll(paths));
    }
  }

  void _save() {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'Add a heading first.');
      return;
    }
    Navigator.of(context).pop(
      BottleneckPageResult(
        title: title,
        solutionNotes: _notesCtrl.text.trim(),
        photoPaths: _photoPaths,
        milestones: _milestones,
      ),
    );
  }

  void _confirmDelete() {
    Navigator.of(context).pop(const BottleneckPageResult(deleted: true));
  }

  String _formatDateShort(String dateKey) {
    try {
      final d = HabitDateUtils.parseLocalDateKey(dateKey);
      return DateFormat('MMM d').format(d);
    } catch (_) {
      return dateKey;
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: AppTheme.systemOverlayStyle,
      child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        appBar: AppBar(
          backgroundColor: AppTheme.systemBackground,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          scrolledUnderElevation: 0,
          leading: IconButton(
            icon: Icon(
              CupertinoIcons.chevron_back,
              size: 22,
              color: AppTheme.labelPrimary,
            ),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          centerTitle: false,
          title: Text(
            widget.habitName.toUpperCase(),
            style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
          ),
          actions: [
            if (_isEditing)
              IconButton(
                key: const Key('bottleneck_delete_button'),
                icon: Icon(
                  CupertinoIcons.trash,
                  size: 18,
                  color: AppTheme.systemRed,
                ),
                onPressed: _confirmDelete,
                tooltip: 'Delete bottleneck',
              ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: TextButton(
                key: const Key('bottleneck_save_button'),
                onPressed: _save,
                child: Text(
                  'Save',
                  style: AppTheme.headline.copyWith(
                    fontSize: 15,
                    color: AppBrand.isNow
                        ? AppTheme.nowOrange
                        : AppTheme.labelPrimary,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 48),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Borderless title heading (Notion-like brutalist entry)
                TextField(
                  key: const Key('bottleneck_title_input'),
                  controller: _titleCtrl,
                  autofocus: !_isEditing,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: TextInputAction.next,
                  maxLines: null,
                  style: AppBrand.isNow
                      ? AppTheme.editorialItalic.copyWith(fontSize: 30)
                      : AppTheme.title2.copyWith(fontSize: 26, height: 1.18),
                  decoration: InputDecoration(
                    hintText: 'Untitled bottleneck',
                    hintStyle: (AppBrand.isNow
                            ? AppTheme.editorialItalic.copyWith(fontSize: 30)
                            : AppTheme.title2
                                .copyWith(fontSize: 26, height: 1.18))
                        .copyWith(color: AppTheme.labelTertiary),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style:
                        AppTheme.caption1.copyWith(color: AppTheme.systemRed),
                  ),
                ],
                const SizedBox(height: 14),
                Divider(
                  height: 0.75,
                  thickness: 0.75,
                  color: AppTheme.separator,
                ),
                const SizedBox(height: 14),

                // Inline brutalistic notes editor (no boxes)
                TextField(
                  key: const Key('bottleneck_solution_input'),
                  controller: _notesCtrl,
                  minLines: 7,
                  maxLines: null,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppTheme.body.copyWith(
                    fontSize: 15.5,
                    height: 1.55,
                  ),
                  decoration: InputDecoration(
                    hintText: 'Write freely. Start a line with [ ] for a task.',
                    hintStyle: AppTheme.body.copyWith(
                      fontSize: 15.5,
                      height: 1.55,
                      color: AppTheme.labelTertiary,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),

                // Quick inline utility bar (text-only, zero chrome clutter)
                const SizedBox(height: 10),
                Row(
                  children: [
                    GestureDetector(
                      key: const Key('bottleneck_insert_checkbox_button'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _insertChecklistLine,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '+ [ ] Checklist',
                          style: AppTheme.caption1.copyWith(
                            fontFamily: AppTheme.headingFont,
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    GestureDetector(
                      key: const Key('bottleneck_add_photo_button'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _pickPhoto,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Text(
                          '+ Photo',
                          style: AppTheme.caption1.copyWith(
                            fontFamily: AppTheme.headingFont,
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                if (_photoPaths.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: _photoPaths.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 10),
                      itemBuilder: (_, idx) {
                        return Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                File(_photoPaths[idx]),
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 76,
                                  height: 76,
                                  color: AppTheme.tertiarySystemBackground,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    CupertinoIcons.photo,
                                    color: AppTheme.labelTertiary,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _photoPaths.removeAt(idx)),
                                child: Container(
                                  width: 20,
                                  height: 20,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(alpha: 0.7),
                                    shape: BoxShape.circle,
                                  ),
                                  alignment: Alignment.center,
                                  child: const Icon(
                                    CupertinoIcons.xmark,
                                    size: 11,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 26),
                Divider(
                  height: 0.75,
                  thickness: 0.75,
                  color: AppTheme.separator,
                ),
                const SizedBox(height: 16),

                // Deadlines / Milestones section (multiple deadlines + notes, zero boxes)
                Row(
                  children: [
                    Text(
                      'DEADLINES',
                      style: AppTheme.eyebrow.copyWith(fontSize: 10.5),
                    ),
                    const Spacer(),
                    GestureDetector(
                      key: const Key('bottleneck_add_milestone_button'),
                      behavior: HitTestBehavior.opaque,
                      onTap: _addMilestone,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          '+ Add deadline',
                          style: AppTheme.caption1.copyWith(
                            fontFamily: AppTheme.headingFont,
                            color: AppBrand.isNow
                                ? AppTheme.nowOrange
                                : AppTheme.labelPrimary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_milestones.isEmpty)
                  Text(
                    'No deadlines yet. Add dates to measure real proof.',
                    style: AppTheme.subheadline.copyWith(
                      color: AppTheme.labelTertiary,
                    ),
                  )
                else
                  for (int i = 0; i < _milestones.length; i++) ...[
                    _MilestoneEditorRow(
                      milestone: _milestones[i],
                      dateLabel: _formatDateShort(_milestones[i].dueDateKey),
                      onToggle: () {
                        HapticFeedback.selectionClick();
                        final cur = _milestones[i];
                        setState(() {
                          _milestones[i] = cur.copyWith(
                            isCompleted: !cur.isCompleted,
                            completedAtMs: !cur.isCompleted
                                ? DateTime.now().millisecondsSinceEpoch
                                : null,
                            clearCompletedAt: cur.isCompleted,
                          );
                        });
                      },
                      onRemove: () =>
                          setState(() => _milestones.removeAt(i)),
                    ),
                    if (i < _milestones.length - 1)
                      Divider(
                        height: 0.75,
                        thickness: 0.75,
                        color: AppTheme.separator,
                      ),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MilestoneEditorRow extends StatelessWidget {
  final BottleneckMilestone milestone;
  final String dateLabel;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  const _MilestoneEditorRow({
    required this.milestone,
    required this.dateLabel,
    required this.onToggle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final days = milestone.daysUntilDue();
    final isOverdue = !milestone.isCompleted && days < 0;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Icon(
                milestone.isCompleted
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
                size: 19,
                color: milestone.isCompleted
                    ? AppTheme.systemGreen
                    : AppTheme.labelTertiary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  milestone.note,
                  style: AppTheme.body.copyWith(
                    fontSize: 14.5,
                    decoration: milestone.isCompleted
                        ? TextDecoration.lineThrough
                        : TextDecoration.none,
                    color: milestone.isCompleted
                        ? AppTheme.labelTertiary
                        : AppTheme.labelPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  milestone.isCompleted
                      ? dateLabel
                      : '$dateLabel · ${BottleneckMilestone.formatDaysLabel(days)}',
                  style: AppTheme.caption2.copyWith(
                    color: isOverdue
                        ? AppTheme.systemRed
                        : AppTheme.labelTertiary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              CupertinoIcons.xmark,
              size: 14,
              color: AppTheme.labelTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
