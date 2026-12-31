import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/bottleneck_media_service.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

class BottleneckPageResult {
  final String title;
  final String solutionNotes;
  final List<String> photoPaths;
  final List<BottleneckMilestone> milestones;
  final bool archived;
  final bool? setOvercome;
  final bool navigateToHome;
  final bool switchToTracker;
  final bool discardChanges;

  const BottleneckPageResult({
    this.title = '',
    this.solutionNotes = '',
    this.photoPaths = const [],
    this.milestones = const [],
    this.archived = false,
    this.setOvercome,
    this.navigateToHome = false,
    this.switchToTracker = false,
    this.discardChanges = false,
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

    final dateKey = HabitDateUtils.toLocalDateKey(picked);
    final formatted = DateFormat('MMM d').format(picked);

    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.36),
      builder: (_) => _MilestoneNoteSheet(formattedDate: formatted),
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

  void _openPhotoViewer(int index) {
    final path = _photoPaths[index];
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss photo',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 190),
      pageBuilder: (ctx, _, __) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(ctx).pop(),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {},
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(ctx).size.height * 0.62,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4.0,
                            child: Image.file(
                              File(path),
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Container(
                                width: 240,
                                height: 180,
                                color: const Color(0xFF1A1A1A),
                                alignment: Alignment.center,
                                child: const Text(
                                  'Photo unavailable',
                                  style: TextStyle(color: Colors.white70),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      key: const Key('bottleneck_photo_overlay_delete'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(ctx).pop();
                        if (mounted &&
                            index >= 0 &&
                            index < _photoPaths.length) {
                          setState(() => _photoPaths.removeAt(index));
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          'Delete',
                          style: AppTheme.body.copyWith(
                            fontSize: 13.5,
                            color: Colors.white.withValues(alpha: 0.88),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  void _popWith({
    bool navigateToHome = false,
    bool switchToTracker = false,
  }) {
    final title = _titleCtrl.text.trim();
    Navigator.of(context).pop(
      BottleneckPageResult(
        title: title,
        solutionNotes: _notesCtrl.text.trim(),
        photoPaths: _photoPaths,
        milestones: _milestones,
        navigateToHome: navigateToHome,
        switchToTracker: switchToTracker,
        discardChanges: title.isEmpty,
      ),
    );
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

  void _confirmOvercome() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(
      BottleneckPageResult(
        setOvercome: !(widget.existing?.isOvercome ?? false),
      ),
    );
  }

  void _confirmArchive() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(const BottleneckPageResult(archived: true));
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
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _popWith();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemOverlayStyle,
        child: Scaffold(
        backgroundColor: AppTheme.systemBackground,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Row 8 Lineless top bar: chevron-only back (returns straight to Home) | chat title | Save
            ZenGlassContainer(
              borderRadius: BorderRadius.zero,
              blurSigma: 24,
              borderColor: Colors.transparent,
              tintColor: AppTheme.glassFill,
              child: SafeArea(
                bottom: false,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: 52,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Row(
                          children: [
                            IconButton(
                              key: const Key('bottleneck_back_home_button'),
                              tooltip: 'Back to Home',
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(
                                minWidth: 40,
                                minHeight: 40,
                              ),
                              icon: Icon(
                                CupertinoIcons.chevron_back,
                                size: 21,
                                color: AppTheme.labelPrimary,
                              ),
                              onPressed: () => _popWith(navigateToHome: true),
                            ),
                            Expanded(
                              child: Text(
                                widget.habitName,
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppBrand.isNow
                                    ? AppTheme.editorialItalic.copyWith(
                                        fontSize: 22,
                                      )
                                    : AppTheme.title3.copyWith(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: -0.32,
                                      ),
                              ),
                            ),
                            TextButton(
                              key: const Key('bottleneck_save_button'),
                              style: TextButton.styleFrom(
                                minimumSize: const Size(44, 40),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                ),
                              ),
                              onPressed: _save,
                              child: Text(
                                'Save',
                                style: AppTheme.headline.copyWith(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w500,
                                  color: AppBrand.isNow
                                      ? AppTheme.nowOrange
                                      : AppTheme.labelPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Unified Tracker | Bottlenecks ▲ strip (matches Screen 03!)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            key: const Key('bottleneck_editor_tab_tracker'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _popWith(switchToTracker: true),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Tracker',
                                  style: AppTheme.body.copyWith(
                                    fontFamily: AppTheme.headingFont,
                                    fontSize: 14.5,
                                    height: 1.3,
                                    fontWeight: FontWeight.w400,
                                    color: AppTheme.labelSecondary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                const SizedBox(width: 7, height: 4.5),
                              ],
                            ),
                          ),
                          const SizedBox(width: 24),
                          GestureDetector(
                            key: const Key('bottleneck_editor_tab_bottlenecks'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => _popWith(),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Bottlenecks',
                                  style: AppTheme.body.copyWith(
                                    fontFamily: AppTheme.headingFont,
                                    fontSize: 14.5,
                                    height: 1.3,
                                    fontWeight: FontWeight.w500,
                                    color: AppTheme.labelPrimary,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                ZenTriangleIndicator(
                                  color: AppTheme.labelPrimary,
                                  width: 7,
                                  height: 4.5,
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
            Expanded(
              child: SafeArea(
                top: false,
                child: CustomScrollView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  slivers: [
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                      // Big 24px underlined bottleneck title (Row 8)
                      TextField(
                        key: const Key('bottleneck_title_input'),
                        controller: _titleCtrl,
                        autofocus: !_isEditing,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.next,
                        maxLines: null,
                        style: AppBrand.isNow
                            ? AppTheme.editorialItalic.copyWith(
                                fontSize: 30,
                              )
                            : AppTheme.title2.copyWith(
                                fontSize: 24,
                                fontWeight: FontWeight.w500,
                                letterSpacing: -0.55,
                                height: 1.28,
                              ),
                        decoration: InputDecoration(
                          hintText: 'Untitled bottleneck',
                          hintStyle: (AppBrand.isNow
                                  ? AppTheme.editorialItalic
                                      .copyWith(fontSize: 30)
                                  : AppTheme.title2.copyWith(
                                      fontSize: 24,
                                      fontWeight: FontWeight.w500,
                                      letterSpacing: -0.55,
                                      height: 1.28,
                                    ))
                              .copyWith(color: AppTheme.labelSecondary),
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
                          style: AppTheme.caption1
                              .copyWith(color: AppTheme.systemRed),
                        ),
                      ],
                      const SizedBox(height: 26),

                      // Notes section (lineless, tight intra-paragraph leading 1.4)
                      Text(
                        'Notes',
                        key: const Key('bottleneck_notes_label'),
                        style: AppTheme.caption1.copyWith(
                          fontSize: 12.5,
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        key: const Key('bottleneck_solution_input'),
                        controller: _notesCtrl,
                        minLines: 2,
                        maxLines: null,
                        textCapitalization: TextCapitalization.sentences,
                        style: AppTheme.body.copyWith(
                          fontSize: 15,
                          height: 1.4,
                        ),
                        decoration: InputDecoration(
                          hintText:
                              'Write freely. Start a line with [ ] for a task.',
                          hintStyle: AppTheme.body.copyWith(
                            fontSize: 15,
                            height: 1.4,
                            color: AppTheme.labelSecondary,
                          ),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),

                      // Attached photos strip inside Notes (only shown when photos exist; + Photo below adds new ones)
                      if (_photoPaths.isNotEmpty) ...[
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 76,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: _photoPaths.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 10),
                            itemBuilder: (_, idx) {
                              final path = _photoPaths[idx];
                              return ZenPressable(
                                onTap: () => _openPhotoViewer(idx),
                                pressedScale: 0.96,
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.file(
                                    File(path),
                                    width: 96,
                                    height: 76,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 96,
                                      height: 76,
                                      color: AppTheme.tertiarySystemBackground,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        CupertinoIcons.photo,
                                        color: AppTheme.labelSecondary,
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      // Inline insert cues (optically aligned with the 22px left rail)
                      const SizedBox(height: 14),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          ZenPressable(
                            key: const Key('bottleneck_insert_checkbox_button'),
                            onTap: _insertChecklistLine,
                            pressedScale: 0.94,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    CupertinoIcons.plus,
                                    size: 13,
                                    color: AppTheme.labelSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Checklist',
                                    style: AppTheme.subheadline.copyWith(
                                      fontSize: 13.5,
                                      height: 1.2,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(width: 24),
                          ZenPressable(
                            key: const Key('bottleneck_add_photo_button'),
                            onTap: _pickPhoto,
                            pressedScale: 0.94,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Icon(
                                    CupertinoIcons.plus,
                                    size: 13,
                                    color: AppTheme.labelSecondary,
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    'Photo',
                                    style: AppTheme.subheadline.copyWith(
                                      fontSize: 13.5,
                                      height: 1.2,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Pure whitespace separation before milestones / + Add deadline (ZERO divider lines!)
                      const SizedBox(height: 28),

                      for (int i = 0; i < _milestones.length; i++) ...[
                        _MilestoneEditorRow(
                          milestone: _milestones[i],
                          dateLabel:
                              _formatDateShort(_milestones[i].dueDateKey),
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
                          const SizedBox(height: 10),
                      ],
                      if (_milestones.isNotEmpty) const SizedBox(height: 14),
                      ZenPressable(
                        key: const Key('bottleneck_add_milestone_button'),
                        onTap: _addMilestone,
                        pressedScale: 0.96,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text(
                            '+ Add deadline',
                            style: AppTheme.headline.copyWith(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w500,
                              color: AppBrand.isNow
                                  ? AppTheme.nowOrange
                                  : AppTheme.labelPrimary,
                            ),
                          ),
                        ),
                      ),
                          ],
                        ),
                      ),
                    ),
                    if (_isEditing)
                      SliverFillRemaining(
                        hasScrollBody: false,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(22, 24, 22, 22),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                TextButton(
                                  key: const Key('bottleneck_overcome_button'),
                                  onPressed: _confirmOvercome,
                                  child: Text(
                                    (widget.existing?.isOvercome ?? false)
                                        ? 'Reopen'
                                        : 'Overcome',
                                    style: AppTheme.caption1.copyWith(
                                      fontFamily: AppTheme.headingFont,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13.5,
                                      color: AppTheme.labelPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 24),
                                TextButton(
                                  key: const Key('bottleneck_archive_button'),
                                  onPressed: _confirmArchive,
                                  child: Text(
                                    'Archive',
                                    style: AppTheme.caption1.copyWith(
                                      fontFamily: AppTheme.headingFont,
                                      fontWeight: FontWeight.w500,
                                      fontSize: 13.5,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _MilestoneNoteSheet extends StatefulWidget {
  final String formattedDate;

  const _MilestoneNoteSheet({required this.formattedDate});

  @override
  State<_MilestoneNoteSheet> createState() => _MilestoneNoteSheetState();
}

class _MilestoneNoteSheetState extends State<_MilestoneNoteSheet> {
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return ZenGlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      blurSigma: 26,
      topBorderOnly: true,
      showShadow: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 16, 22, 22 + bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Deadline · ${widget.formattedDate}',
                style: AppBrand.isNow
                    ? AppTheme.editorialItalic.copyWith(fontSize: 22)
                    : AppTheme.title3,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('milestone_note_input'),
                controller: _noteCtrl,
                autofocus: true,
                minLines: 1,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                style: AppTheme.body,
                decoration: const InputDecoration(
                  hintText: 'What should be done by this date?',
                ),
              ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(null),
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
                        Navigator.of(context).pop(_noteCtrl.text.trim()),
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
