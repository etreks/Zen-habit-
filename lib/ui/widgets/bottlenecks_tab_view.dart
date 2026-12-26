import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/bottleneck_media_service.dart';
import 'package:intl/intl.dart';

class BottlenecksTabView extends StatefulWidget {
  final String habitName;
  final Color accentColor;
  final List<BottleneckItem> bottlenecks;
  final Map<String, int> dedicatedMinutesById;
  final String? selectedBottleneckId;
  final Future<void> Function(
    String title,
    String solutionNotes,
    List<String> photoPaths,
  ) onCreate;
  final Future<void> Function(
    BottleneckItem item,
    String title,
    String solutionNotes,
    List<String> photoPaths,
  ) onUpdate;
  final Future<void> Function(BottleneckItem item, bool overcome)
      onToggleOvercome;
  final Future<void> Function(BottleneckItem item) onDelete;
  final void Function(BottleneckItem item) onFocusNow;

  const BottlenecksTabView({
    super.key,
    required this.habitName,
    required this.accentColor,
    required this.bottlenecks,
    required this.dedicatedMinutesById,
    required this.selectedBottleneckId,
    required this.onCreate,
    required this.onUpdate,
    required this.onToggleOvercome,
    required this.onDelete,
    required this.onFocusNow,
  });

  @override
  State<BottlenecksTabView> createState() => _BottlenecksTabViewState();
}

class _BottlenecksTabViewState extends State<BottlenecksTabView>
    with AutomaticKeepAliveClientMixin {
  final Set<String> _expandedIds = <String>{};

  @override
  bool get wantKeepAlive => true;

  void _openPhotoViewer(String path) {
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (ctx, _, __) {
          return Scaffold(
            backgroundColor: Colors.black,
            appBar: AppBar(
              backgroundColor: Colors.transparent,
              iconTheme: const IconThemeData(color: Colors.white),
              elevation: 0,
            ),
            body: Center(
              child: InteractiveViewer(
                minScale: 0.7,
                maxScale: 4.0,
                child: Image.file(
                  File(path),
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Text(
                    'Photo unavailable',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _showEditorSheet({BottleneckItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final solutionCtrl =
        TextEditingController(text: existing?.solutionNotes ?? '');
    final photoPaths = List<String>.from(existing?.photoPaths ?? const []);

    final result = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.secondarySystemBackground,
      barrierColor: Colors.black.withValues(alpha: 0.48),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, bottomInset + 20),
              child: SingleChildScrollView(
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
                    const SizedBox(height: 22),
                    TextField(
                      key: const Key('bottleneck_title_input'),
                      controller: titleCtrl,
                      autofocus: existing == null,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.next,
                      style: AppTheme.title3.copyWith(
                        fontSize: 21,
                        height: 1.25,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Name Bottleneck',
                        hintStyle: AppTheme.title3.copyWith(
                          fontSize: 21,
                          height: 1.25,
                          color: AppTheme.labelTertiary,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      key: const Key('bottleneck_solution_input'),
                      controller: solutionCtrl,
                      minLines: 7,
                      maxLines: 12,
                      textCapitalization: TextCapitalization.sentences,
                      style: AppTheme.callout.copyWith(
                        fontSize: 15,
                        height: 1.45,
                        color: AppTheme.labelPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: 'Write how you will tackle this.',
                        hintStyle: AppTheme.callout.copyWith(
                          fontSize: 15,
                          height: 1.45,
                          color: AppTheme.labelTertiary,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                    if (photoPaths.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        height: 64,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: photoPaths.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final path = photoPaths[idx];
                            return Stack(
                              clipBehavior: Clip.none,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(10),
                                  child: Image.file(
                                    File(path),
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => Container(
                                      width: 64,
                                      height: 64,
                                      color: AppTheme.tertiarySystemBackground,
                                      alignment: Alignment.center,
                                      child: Icon(
                                        CupertinoIcons.photo,
                                        size: 18,
                                        color: AppTheme.labelTertiary,
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  top: 3,
                                  right: 3,
                                  child: GestureDetector(
                                    onTap: () {
                                      setSheetState(
                                        () => photoPaths.removeAt(idx),
                                      );
                                    },
                                    child: Container(
                                      width: 20,
                                      height: 20,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.72,
                                        ),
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
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (existing != null)
                          GestureDetector(
                            key: const Key('bottleneck_delete_button'),
                            behavior: HitTestBehavior.opaque,
                            onTap: () => Navigator.of(ctx).pop('delete'),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'Delete',
                                style: AppTheme.caption1.copyWith(
                                  fontFamily: AppTheme.headingFont,
                                  fontSize: 13,
                                  color: AppTheme.systemRed,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        GestureDetector(
                          key: const Key('bottleneck_add_photo_button'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () async {
                            final picked = await BottleneckMediaService
                                .pickAndPersistPhotos();
                            if (picked.isNotEmpty) {
                              setSheetState(() => photoPaths.addAll(picked));
                            }
                          },
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  CupertinoIcons.photo_on_rectangle,
                                  size: 15,
                                  color: AppTheme.labelPrimary,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Add photo',
                                  style: AppTheme.caption1.copyWith(
                                    fontFamily: AppTheme.headingFont,
                                    fontSize: 13,
                                    color: AppTheme.labelPrimary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      key: const Key('bottleneck_save_button'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.labelPrimary,
                        foregroundColor: AppTheme.systemBackground,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () {
                        if (titleCtrl.text.trim().isEmpty) return;
                        Navigator.of(ctx).pop('save');
                      },
                      child: Text(
                        existing == null ? 'Add Bottleneck' : 'Save',
                        style: AppTheme.headline.copyWith(
                          fontSize: 15.5,
                          color: AppTheme.systemBackground,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (result == 'save') {
      final t = titleCtrl.text.trim();
      final s = solutionCtrl.text.trim();
      if (t.isNotEmpty) {
        if (existing == null) {
          await widget.onCreate(t, s, photoPaths);
        } else {
          await widget.onUpdate(existing, t, s, photoPaths);
        }
      }
    } else if (result == 'delete' && existing != null) {
      await widget.onDelete(existing);
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    Theme.of(context);
    final active = widget.bottlenecks.where((b) => !b.isOvercome).toList();

    return Stack(
      children: [
        if (active.isEmpty)
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 40),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppTheme.secondarySystemBackground,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppTheme.cardBorder),
                    ),
                    alignment: Alignment.center,
                    child: Icon(
                      CupertinoIcons.chevron_right_2,
                      size: 17,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No bottlenecks yet',
                    style: AppTheme.headline,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tap + to capture a challenge, book, or project for ${widget.habitName} along with your approach.',
                    textAlign: TextAlign.center,
                    style: AppTheme.subheadline,
                  ),
                ],
              ),
            ),
          )
        else
          ListView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
            children: [
              Container(
                decoration: AppTheme.obsidianCardDecoration(radius: 16),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    for (int i = 0; i < active.length; i++) ...[
                      _BottleneckToggleRow(
                        item: active[i],
                        minutes:
                            widget.dedicatedMinutesById[active[i].id] ?? 0,
                        isExpanded: _expandedIds.contains(active[i].id),
                        isSelectedForTimer:
                            widget.selectedBottleneckId == active[i].id,
                        accentColor: widget.accentColor,
                        onToggleExpand: () {
                          setState(() {
                            if (_expandedIds.contains(active[i].id)) {
                              _expandedIds.remove(active[i].id);
                            } else {
                              _expandedIds.add(active[i].id);
                            }
                          });
                        },
                        onFocusNow: () => widget.onFocusNow(active[i]),
                        onEdit: () => _showEditorSheet(existing: active[i]),
                        onToggleOvercome: () =>
                            widget.onToggleOvercome(active[i], true),
                        onOpenPhoto: _openPhotoViewer,
                      ),
                      if (i < active.length - 1)
                        Divider(
                          height: 0.75,
                          thickness: 0.75,
                          indent: 16,
                          endIndent: 16,
                          color: AppTheme.separator,
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),

        // Minimalist floating + button (bottlenecks are only created by tapping +)
        Positioned(
          right: 18,
          bottom: 20,
          child: SafeArea(
            top: false,
            child: GestureDetector(
              key: const Key('add_bottleneck_fab'),
              onTap: () => _showEditorSheet(),
              child: Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  color: AppTheme.labelPrimary,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: AppTheme.isDark ? 0.36 : 0.14,
                      ),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  CupertinoIcons.plus,
                  size: 22,
                  color: AppTheme.systemBackground,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _BottleneckToggleRow extends StatelessWidget {
  final BottleneckItem item;
  final int minutes;
  final bool isExpanded;
  final bool isSelectedForTimer;
  final Color accentColor;
  final VoidCallback onToggleExpand;
  final VoidCallback onFocusNow;
  final VoidCallback onEdit;
  final VoidCallback onToggleOvercome;
  final void Function(String path) onOpenPhoto;

  const _BottleneckToggleRow({
    required this.item,
    required this.minutes,
    required this.isExpanded,
    required this.isSelectedForTimer,
    required this.accentColor,
    required this.onToggleExpand,
    required this.onFocusNow,
    required this.onEdit,
    required this.onToggleOvercome,
    required this.onOpenPhoto,
  });

  @override
  Widget build(BuildContext context) {
    final dedicatedLabel = BottleneckItem.formatDedicatedTime(minutes);
    final overcomeDate = item.overcomeAtMs != null
        ? DateFormat('MMM d').format(
            DateTime.fromMillisecondsSinceEpoch(item.overcomeAtMs!),
          )
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          key: Key('bottleneck_toggle_${item.id}'),
          onTap: onToggleExpand,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 15),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 170),
                  curve: Curves.easeOutCubic,
                  child: Icon(
                    CupertinoIcons.chevron_right,
                    size: 13,
                    color: AppTheme.labelSecondary,
                  ),
                ),
                const SizedBox(width: 11),
                if (item.isOvercome) ...[
                  Icon(
                    CupertinoIcons.checkmark_circle_fill,
                    size: 15,
                    color: AppTheme.systemGreen,
                  ),
                  const SizedBox(width: 8),
                ] else if (isSelectedForTimer) ...[
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accentColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: AppTheme.headline.copyWith(
                          fontSize: 15,
                          color: item.isOvercome
                              ? AppTheme.labelSecondary
                              : AppTheme.labelPrimary,
                          decoration: item.isOvercome
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                          decorationColor: AppTheme.labelTertiary,
                        ),
                      ),
                      if (item.isOvercome && overcomeDate != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Overcome $overcomeDate',
                          style: AppTheme.caption2,
                        ),
                      ] else if (!item.isOvercome && isSelectedForTimer) ...[
                        const SizedBox(height: 2),
                        Text(
                          'Default',
                          style: AppTheme.caption2.copyWith(
                            color: AppTheme.labelSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  dedicatedLabel,
                  key: Key('bottleneck_time_${item.id}'),
                  style: AppTheme.footnote.copyWith(
                    fontFamily: minutes > 0
                        ? AppTheme.headingFont
                        : AppTheme.bodyFont,
                    color: minutes > 0
                        ? AppTheme.labelPrimary
                        : AppTheme.labelTertiary,
                    fontWeight: minutes > 0 ? FontWeight.w500 : FontWeight.w400,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 170),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: isExpanded
              ? Container(
                  padding: const EdgeInsets.fromLTRB(39, 0, 16, 15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (item.solutionNotes.isNotEmpty)
                        Text(
                          item.solutionNotes,
                          style: AppTheme.subheadline.copyWith(
                            color:
                                AppTheme.labelPrimary.withValues(alpha: 0.85),
                            height: 1.5,
                          ),
                        )
                      else if (item.photoPaths.isEmpty)
                        Text(
                          'No solution or approach written yet.',
                          style: AppTheme.footnote.copyWith(
                            color: AppTheme.labelTertiary,
                            fontStyle: FontStyle.italic,
                          ),
                        ),

                // Attached photos strip (tap any photo for full-screen zoom viewer)
                if (item.photoPaths.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 76,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: item.photoPaths.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 8),
                      itemBuilder: (_, idx) {
                        final path = item.photoPaths[idx];
                        return GestureDetector(
                          key: Key('bottleneck_photo_${item.id}_$idx'),
                          onTap: () => onOpenPhoto(path),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              width: 76,
                              height: 76,
                              decoration: BoxDecoration(
                                color: AppTheme.tertiarySystemBackground,
                                border: Border.all(color: AppTheme.cardBorder),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Image.file(
                                File(path),
                                width: 76,
                                height: 76,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Center(
                                  child: Icon(
                                    CupertinoIcons.photo,
                                    size: 18,
                                    color: AppTheme.labelTertiary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],

                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (!item.isOvercome)
                      _ActionPill(
                        key: Key('bottleneck_focus_${item.id}'),
                        icon: CupertinoIcons.play_fill,
                        label: 'Focus',
                        filled: true,
                        onTap: onFocusNow,
                      ),
                    _ActionPill(
                      key: Key('bottleneck_edit_${item.id}'),
                      icon: CupertinoIcons.pencil,
                      label: 'Edit',
                      onTap: onEdit,
                    ),
                      _ActionPill(
                        key: Key(
                          item.isOvercome
                              ? 'bottleneck_reopen_${item.id}'
                              : 'bottleneck_overcome_${item.id}',
                        ),
                        icon: item.isOvercome
                            ? CupertinoIcons.arrow_uturn_left
                            : CupertinoIcons.checkmark,
                        label: item.isOvercome ? 'Reopen' : 'Overcome',
                        accentColor:
                            item.isOvercome ? null : AppTheme.systemGreen,
                        onTap: onToggleOvercome,
                      ),
                    ],
                  ),
                ],
              ),
            )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

class _ActionPill extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool filled;
  final Color? accentColor;
  final VoidCallback onTap;

  const _ActionPill({
    super.key,
    required this.icon,
    required this.label,
    this.filled = false,
    this.accentColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled
        ? AppTheme.systemBackground
        : (accentColor ?? AppTheme.labelSecondary);
    final bg = filled
        ? AppTheme.labelPrimary
        : AppTheme.tertiarySystemBackground;

    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(100),
          border: filled
              ? null
              : Border.all(
                  color: accentColor?.withValues(alpha: 0.3) ??
                      AppTheme.cardBorder,
                ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 5),
            Text(
              label,
              style: AppTheme.caption1.copyWith(
                fontFamily: AppTheme.headingFont,
                color: fg,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
