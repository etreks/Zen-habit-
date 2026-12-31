import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

/// Minimalist Archive screen inside Settings listing every archived bottleneck
/// across all chats. This is the only place in Zen where a bottleneck can be
/// permanently deleted (alongside one-tap Restore).
class ArchivedBottlenecksScreen extends StatefulWidget {
  final AppDatabase db;

  const ArchivedBottlenecksScreen({
    super.key,
    required this.db,
  });

  @override
  State<ArchivedBottlenecksScreen> createState() =>
      _ArchivedBottlenecksScreenState();
}

class _ArchivedBottlenecksScreenState extends State<ArchivedBottlenecksScreen> {
  List<ArchivedBottleneckEntry> _entries = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final entries = await widget.db.getArchivedBottlenecks();
    if (mounted) {
      setState(() {
        _entries = entries;
        _loading = false;
      });
    }
  }

  Future<void> _restore(ArchivedBottleneckEntry entry) async {
    HapticFeedback.selectionClick();
    await widget.db.updateBottleneck(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
      isArchived: false,
    );
    await _load();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(ZenAccountService(db: widget.db).syncNow());
  }

  Future<void> _deletePermanently(ArchivedBottleneckEntry entry) async {
    HapticFeedback.mediumImpact();
    final account = ZenAccountService(db: widget.db);
    await account.deleteSharedBottleneck(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
    );
    await widget.db.deleteBottleneck(
      habitId: entry.habit.id,
      bottleneckId: entry.bottleneck.id,
    );
    await account.recordDeletedBottleneckId(entry.bottleneck.id);
    await _load();
    unawaited(ZenWidgetService.syncFromDatabase(widget.db));
    unawaited(account.syncNow());
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ZenGlassContainer(
            borderRadius: BorderRadius.zero,
            blurSigma: 24,
            borderColor: Colors.transparent,
            tintColor: AppTheme.glassFill,
            child: SafeArea(
              bottom: false,
              child: SizedBox(
                height: 52,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(
                    children: [
                      IconButton(
                        key: const Key('archive_back_button'),
                        icon: Icon(
                          CupertinoIcons.chevron_back,
                          size: 21,
                          color: AppTheme.labelPrimary,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          'Archive',
                          key: const Key('archive_screen_title'),
                          textAlign: TextAlign.center,
                          style: AppTheme.title3.copyWith(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w500,
                            letterSpacing: -0.32,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 48,
                        child: _entries.isNotEmpty
                            ? Text(
                                '${_entries.length}',
                                textAlign: TextAlign.right,
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 12.5,
                                  color: AppTheme.labelSecondary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _loading
                ? const Center(child: CupertinoActivityIndicator(radius: 13))
                : _entries.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 36),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'No archived bottlenecks',
                                style: AppTheme.headline.copyWith(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Archived bottlenecks appear here. Restore them anytime or delete them permanently.',
                                textAlign: TextAlign.center,
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 13,
                                  height: 1.45,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.separated(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 48),
                        itemCount: _entries.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 0.5,
                          color: AppTheme.isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                        itemBuilder: (_, idx) {
                          final entry = _entries[idx];
                          final bn = entry.bottleneck;
                          final accent = GoogleCalendarColors.byId(
                            entry.habit.calendarColorId,
                          ).color;
                          final notes = bn.solutionNotes.trim();
                          final dedicated = entry.dedicatedMinutes > 0
                              ? BottleneckItem.formatDedicatedTime(
                                  entry.dedicatedMinutes,
                                )
                              : null;

                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 7,
                                      height: 7,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accent,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        entry.habit.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: AppTheme.caption1.copyWith(
                                          fontSize: 12.5,
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                    ),
                                    if (dedicated != null)
                                      Text(
                                        dedicated,
                                        style: AppTheme.caption1.copyWith(
                                          fontSize: 12.5,
                                          color: AppTheme.labelSecondary,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  bn.title,
                                  style: AppTheme.headline.copyWith(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w500,
                                    letterSpacing: -0.22,
                                    height: 1.35,
                                  ),
                                ),
                                if (notes.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    notes,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTheme.body.copyWith(
                                      fontSize: 14,
                                      height: 1.4,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    ZenPressable(
                                      key: Key('archive_restore_${bn.id}'),
                                      onTap: () => _restore(entry),
                                      pressedScale: 0.94,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          'Restore',
                                          style: AppTheme.subheadline.copyWith(
                                            fontFamily: AppTheme.headingFont,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 13.5,
                                            color: AppTheme.labelPrimary,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 24),
                                    ZenPressable(
                                      key: Key('archive_delete_${bn.id}'),
                                      onTap: () => _deletePermanently(entry),
                                      pressedScale: 0.94,
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 4,
                                        ),
                                        child: Text(
                                          'Delete',
                                          style: AppTheme.subheadline.copyWith(
                                            fontFamily: AppTheme.headingFont,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 13.5,
                                            color: AppTheme.systemRed,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
