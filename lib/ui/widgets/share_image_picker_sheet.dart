import 'dart:async';
import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

class SharedImageSaveResult {
  final Habit habit;
  final BottleneckItem bottleneck;

  const SharedImageSaveResult({
    required this.habit,
    required this.bottleneck,
  });
}

/// Modal flow triggered when sharing a screenshot or photo from Android Share Sheet
/// directly into a Zen/Now chat (via Direct Share Shortcuts) or into the app icon.
///
/// - If [initialHabitId] is set (Direct Share chat tapped), jumps straight to
///   choosing which Bottleneck in that chat should receive the image(s).
/// - Otherwise lets the user choose a Chat first, then choose a Bottleneck.
Future<SharedImageSaveResult?> showShareImageToBottleneckSheet({
  required BuildContext context,
  required AppDatabase db,
  required List<String> photoPaths,
  String? initialHabitId,
}) async {
  if (photoPaths.isEmpty) return null;
  return showModalBottomSheet<SharedImageSaveResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    builder: (_) => _ShareImageToBottleneckSheet(
      db: db,
      photoPaths: photoPaths,
      initialHabitId: initialHabitId,
    ),
  );
}

class _ShareImageToBottleneckSheet extends StatefulWidget {
  final AppDatabase db;
  final List<String> photoPaths;
  final String? initialHabitId;

  const _ShareImageToBottleneckSheet({
    required this.db,
    required this.photoPaths,
    this.initialHabitId,
  });

  @override
  State<_ShareImageToBottleneckSheet> createState() =>
      _ShareImageToBottleneckSheetState();
}

class _ShareImageToBottleneckSheetState
    extends State<_ShareImageToBottleneckSheet> {
  List<Habit> _habits = const [];
  Habit? _selectedHabit;
  List<BottleneckItem> _bottlenecks = const [];
  String? _pinnedBottleneckId;
  bool _loading = true;
  bool _saving = false;
  bool _creatingNew = false;
  final TextEditingController _newTitleCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void dispose() {
    _newTitleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    final habits = (await widget.db.getTopLevelHabits())
        .where((h) => h.type == 'timed')
        .toList();
    Habit? matched;
    if (widget.initialHabitId != null && widget.initialHabitId!.isNotEmpty) {
      for (final h in habits) {
        if (h.id == widget.initialHabitId) {
          matched = h;
          break;
        }
      }
    }
    if (!mounted) return;
    setState(() {
      _habits = habits;
    });
    if (matched != null) {
      await _selectHabit(matched);
    } else {
      setState(() => _loading = false);
    }
  }

  Future<void> _selectHabit(Habit habit) async {
    setState(() {
      _selectedHabit = habit;
      _loading = true;
      _creatingNew = false;
    });
    final all = await widget.db.getBottlenecksForHabit(habit.id);
    final active = all.where((b) => b.isActive).toList();
    final pinnedId = await widget.db.getPinnedBottleneckId(habit.id);
    if (pinnedId != null) {
      final idx = active.indexWhere((b) => b.id == pinnedId);
      if (idx > 0) {
        final pinned = active.removeAt(idx);
        active.insert(0, pinned);
      }
    }
    if (!mounted) return;
    setState(() {
      _bottlenecks = active;
      _pinnedBottleneckId = pinnedId;
      _loading = false;
    });
  }

  Future<void> _attachToExisting(BottleneckItem bn) async {
    final habit = _selectedHabit;
    if (habit == null || _saving) return;
    setState(() => _saving = true);
    HapticFeedback.selectionClick();
    try {
      final mergedPhotos = <String>[...bn.photoPaths, ...widget.photoPaths];
      final updated = await widget.db.updateBottleneck(
        habitId: habit.id,
        bottleneckId: bn.id,
        photoPaths: mergedPhotos,
      );
      final sharedLink = await widget.db.getSharedChatLink(habit.id);
      final acct = ZenAccountService(db: widget.db);
      if (updated != null && sharedLink != null) {
        unawaited(
          acct.pushSharedBottleneckEdit(
            habitId: habit.id,
            bottleneck: updated,
          ),
        );
      }
      unawaited(acct.syncNow());
      if (mounted) {
        Navigator.of(context).pop(
          SharedImageSaveResult(habit: habit, bottleneck: updated ?? bn),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createNewWithPhotos() async {
    final habit = _selectedHabit;
    final title = _newTitleCtrl.text.trim();
    if (habit == null || title.isEmpty || _saving) return;
    setState(() => _saving = true);
    HapticFeedback.selectionClick();
    try {
      final created = await widget.db.createBottleneck(
        habitId: habit.id,
        title: title,
        photoPaths: widget.photoPaths,
      );
      final sharedLink = await widget.db.getSharedChatLink(habit.id);
      final acct = ZenAccountService(db: widget.db);
      if (sharedLink != null) {
        unawaited(
          acct.pushSharedBottleneckEdit(
            habitId: habit.id,
            bottleneck: created,
          ),
        );
      }
      unawaited(acct.syncNow());
      if (mounted) {
        Navigator.of(context).pop(
          SharedImageSaveResult(habit: habit, bottleneck: created),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final selected = _selectedHabit;
    final accent = selected != null
        ? GoogleCalendarColors.byId(selected.calendarColorId).color
        : AppTheme.labelPrimary;

    return ZenGlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      blurSigma: 26,
      topBorderOnly: true,
      showShadow: true,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 22 + bottomInset),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 34,
                    height: 3.5,
                    decoration: BoxDecoration(
                      color: AppTheme.quaternarySystemFill,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    if (selected != null) ...[
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => setState(() {
                          _selectedHabit = null;
                          _creatingNew = false;
                        }),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10, top: 4, bottom: 4),
                          child: Icon(
                            CupertinoIcons.chevron_back,
                            size: 18,
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                      ),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            selected != null
                                ? selected.name
                                : 'Add to ${AppBrand.appName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.title3.copyWith(fontSize: 17.5),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            selected != null
                                ? 'Choose a bottleneck for ${widget.photoPaths.length == 1 ? 'this image' : '${widget.photoPaths.length} images'}'
                                : 'Choose a chat',
                            style: AppTheme.caption1.copyWith(
                              color: AppTheme.labelSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Shared screenshot preview strip
                SizedBox(
                  height: 74,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: widget.photoPaths.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Image.file(
                        File(widget.photoPaths[i]),
                        width: 74,
                        height: 74,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Divider(
                  height: 1,
                  thickness: 0.5,
                  color: AppTheme.separator,
                ),
                const SizedBox(height: 8),
                if (_loading || _saving)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: Center(child: CupertinoActivityIndicator()),
                  )
                else if (selected == null)
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _habits.length,
                      separatorBuilder: (_, __) => Divider(
                        height: 1,
                        thickness: 0.5,
                        color: AppTheme.separator,
                      ),
                      itemBuilder: (_, i) {
                        final h = _habits[i];
                        final col =
                            GoogleCalendarColors.byId(h.calendarColorId).color;
                        return InkWell(
                          onTap: () => _selectHabit(h),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 14,
                              horizontal: 2,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 12,
                                  height: 12,
                                  decoration: BoxDecoration(
                                    color: col,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    h.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.body.copyWith(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Icon(
                                  CupertinoIcons.chevron_right,
                                  size: 14,
                                  color: AppTheme.labelTertiary,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  )
                else
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_bottlenecks.isEmpty && !_creatingNew)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: Text(
                                'No bottlenecks in this chat yet.',
                                style: AppTheme.subheadline.copyWith(
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ),
                          for (int i = 0; i < _bottlenecks.length; i++) ...[
                            if (i > 0)
                              Divider(
                                height: 1,
                                thickness: 0.5,
                                color: AppTheme.separator,
                              ),
                            InkWell(
                              onTap: () => _attachToExisting(_bottlenecks[i]),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                  horizontal: 2,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _bottlenecks[i].title,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.body.copyWith(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    if (_pinnedBottleneckId ==
                                        _bottlenecks[i].id) ...[
                                      const SizedBox(width: 8),
                                      Icon(
                                        CupertinoIcons.pin_fill,
                                        size: 13,
                                        color: accent,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          if (_creatingNew) ...[
                            TextField(
                              controller: _newTitleCtrl,
                              autofocus: true,
                              textCapitalization: TextCapitalization.sentences,
                              style: AppTheme.body.copyWith(fontSize: 16),
                              decoration: const InputDecoration(
                                hintText: 'New bottleneck title…',
                              ),
                              onSubmitted: (_) => _createNewWithPhotos(),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                TextButton(
                                  onPressed: () =>
                                      setState(() => _creatingNew = false),
                                  child: Text(
                                    'Cancel',
                                    style: AppTheme.footnote.copyWith(
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                FilledButton(
                                  onPressed: _createNewWithPhotos,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppTheme.labelPrimary,
                                    foregroundColor: AppTheme.systemBackground,
                                    shape: const StadiumBorder(),
                                  ),
                                  child: Text(
                                    'Create & add',
                                    style: AppTheme.headline.copyWith(
                                      fontSize: 13.5,
                                      color: AppTheme.systemBackground,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ] else
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ZenPressable(
                                onTap: () =>
                                    setState(() => _creatingNew = true),
                                pressedScale: 0.96,
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 8),
                                  child: Text(
                                    '+ New bottleneck',
                                    style: AppTheme.subheadline.copyWith(
                                      fontSize: 14.5,
                                      color: AppTheme.labelSecondary,
                                    ),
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
      ),
    );
  }
}
