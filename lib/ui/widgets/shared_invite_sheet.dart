import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/models/shared_chat.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/widgets/account_auth_sheet.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:share_plus/share_plus.dart';

/// Admin flow: select which bottlenecks inside [habit] to share, then generate
/// a one-time invitation link (`https://zen-focus-app.netlify.app/?invite=...`).
Future<SharedInviteCreated?> showCreateSharedInviteSheet({
  required BuildContext context,
  required AppDatabase db,
  required Habit habit,
  required List<BottleneckItem> activeBottlenecks,
  required List<BottleneckItem> allHabitBottlenecks,
}) async {
  final accountService = ZenAccountService(db: db);
  var session = await accountService.getSession();
  if (session == null) {
    if (!context.mounted) return null;
    session = await showZenAccountAuthSheet(
      context: context,
      accountService: accountService,
    );
    if (session == null || !context.mounted) return null;
  }

  final selectedIds = <String>{};
  SharedInviteCreated? created;
  bool busy = false;
  String? error;

  return showModalBottomSheet<SharedInviteCreated>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final maxListHeight = MediaQuery.of(ctx).size.height * 0.44;
          return ZenGlassContainer(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            blurSigma: 26,
            topBorderOnly: true,
            showShadow: true,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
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
                    const SizedBox(height: 18),
                    if (created == null) ...[
                      Text(
                        'Invite to ${habit.name}',
                        style: AppTheme.title3.copyWith(fontSize: 19),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Choose which bottlenecks this one-time link will unlock. Their focus tracker stays private.',
                        style: AppTheme.caption1.copyWith(
                          fontSize: 13,
                          height: 1.4,
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                      const SizedBox(height: 16),
                      if (activeBottlenecks.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 20),
                          child: Text(
                            'Add at least one bottleneck to this chat before creating an invite link.',
                            style: AppTheme.subheadline.copyWith(
                              color: AppTheme.labelSecondary,
                            ),
                          ),
                        )
                      else ...[
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${selectedIds.length} of ${activeBottlenecks.length} selected',
                              style: AppTheme.caption1.copyWith(
                                color: AppTheme.labelSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            GestureDetector(
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setSheetState(() {
                                  if (selectedIds.length ==
                                      activeBottlenecks.length) {
                                    selectedIds.clear();
                                  } else {
                                    selectedIds.addAll(
                                      activeBottlenecks.map((b) => b.id),
                                    );
                                  }
                                });
                              },
                              child: Text(
                                selectedIds.length == activeBottlenecks.length
                                    ? 'Clear'
                                    : 'Select all',
                                style: AppTheme.caption1.copyWith(
                                  fontFamily: AppTheme.headingFont,
                                  fontWeight: FontWeight.w500,
                                  color: AppTheme.labelPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ConstrainedBox(
                          constraints: BoxConstraints(maxHeight: maxListHeight),
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: activeBottlenecks.length,
                            separatorBuilder: (_, __) => Divider(
                              height: 1,
                              thickness: 0.5,
                              color: AppTheme.isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.06),
                            ),
                            itemBuilder: (_, idx) {
                              final bn = activeBottlenecks[idx];
                              final checked = selectedIds.contains(bn.id);
                              return InkWell(
                                key: Key('invite_pick_bn_${bn.id}'),
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  setSheetState(() {
                                    if (checked) {
                                      selectedIds.remove(bn.id);
                                    } else {
                                      selectedIds.add(bn.id);
                                    }
                                    error = null;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        checked
                                            ? CupertinoIcons
                                                .check_mark_circled_solid
                                            : CupertinoIcons.circle,
                                        size: 19,
                                        color: checked
                                            ? AppTheme.labelPrimary
                                            : AppTheme.labelSecondary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              bn.title,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTheme.body.copyWith(
                                                fontFamily: AppTheme.headingFont,
                                                fontWeight: FontWeight.w500,
                                                fontSize: 14.5,
                                              ),
                                            ),
                                            if (bn.milestones.isNotEmpty)
                                              Text(
                                                '${bn.milestones.length} ${bn.milestones.length == 1 ? 'deadline' : 'deadlines'}',
                                                style: AppTheme.caption1
                                                    .copyWith(
                                                  color:
                                                      AppTheme.labelSecondary,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 10),
                        Text(
                          error!,
                          style: AppTheme.caption1.copyWith(
                            color: AppTheme.systemRed,
                          ),
                        ),
                      ],
                      const SizedBox(height: 18),
                      FilledButton(
                        key: const Key('create_one_time_invite_button'),
                        onPressed: (busy || selectedIds.isEmpty)
                            ? null
                            : () async {
                                setSheetState(() {
                                  busy = true;
                                  error = null;
                                });
                                final chosen = activeBottlenecks
                                    .where((b) => selectedIds.contains(b.id))
                                    .toList();
                                final res =
                                    await accountService.createSharedInvite(
                                  habit: habit,
                                  selectedBottlenecks: chosen,
                                  allHabitBottlenecks: allHabitBottlenecks,
                                );
                                if (!ctx.mounted) return;
                                if (res.ok && res.invite != null) {
                                  HapticFeedback.mediumImpact();
                                  setSheetState(() {
                                    created = res.invite;
                                    busy = false;
                                  });
                                } else {
                                  setSheetState(() {
                                    error = res.error ??
                                        'Could not create invite link.';
                                    busy = false;
                                  });
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.labelPrimary,
                          foregroundColor: AppTheme.systemBackground,
                          disabledBackgroundColor:
                              AppTheme.tertiarySystemBackground,
                          disabledForegroundColor: AppTheme.labelSecondary,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: const StadiumBorder(),
                        ),
                        child: busy
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.systemBackground,
                                ),
                              )
                            : Text(
                                selectedIds.isEmpty
                                    ? 'Select bottlenecks'
                                    : 'Create one-time link (${selectedIds.length})',
                                style: AppTheme.headline.copyWith(
                                  fontSize: 14.5,
                                  color: selectedIds.isEmpty
                                      ? AppTheme.labelSecondary
                                      : AppTheme.systemBackground,
                                ),
                              ),
                      ),
                    ] else ...[
                      Text(
                        'One-time invite ready',
                        style: AppTheme.title3.copyWith(fontSize: 19),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Unlocks ${created!.bottleneckCount} ${created!.bottleneckCount == 1 ? 'bottleneck' : 'bottlenecks'} in ${habit.name}. Expires automatically once one person joins.',
                        style: AppTheme.caption1.copyWith(
                          fontSize: 13,
                          height: 1.4,
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.tertiarySystemBackground,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: SelectableText(
                          created!.inviteUrl,
                          key: const Key('generated_invite_url_text'),
                          style: AppTheme.caption1.copyWith(
                            fontSize: 13,
                            color: AppTheme.labelPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              key: const Key('copy_invite_link_button'),
                              onPressed: () async {
                                await Clipboard.setData(
                                  ClipboardData(text: created!.inviteUrl),
                                );
                                HapticFeedback.selectionClick();
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop(created);
                                }
                              },
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppTheme.labelPrimary,
                                side: BorderSide(color: AppTheme.cardBorder),
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: const StadiumBorder(),
                              ),
                              child: const Text('Copy link'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: FilledButton(
                              key: const Key('share_invite_link_button'),
                              onPressed: () async {
                                HapticFeedback.selectionClick();
                                final url = created!.inviteUrl;
                                await Share.share(
                                  'Join "${habit.name}" on Zen (one-time link):\n$url',
                                  subject: 'Zen invite — ${habit.name}',
                                );
                                if (ctx.mounted) {
                                  Navigator.of(ctx).pop(created);
                                }
                              },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.labelPrimary,
                                foregroundColor: AppTheme.systemBackground,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: const StadiumBorder(),
                              ),
                              child: const Text('Share'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Join flow: triggered either automatically from a deep link or manually by
/// pasting a one-time invitation link/code.
Future<String?> showJoinSharedChatSheet({
  required BuildContext context,
  required AppDatabase db,
  String? initialTokenOrUrl,
}) async {
  final accountService = ZenAccountService(db: db);
  final inputCtrl = TextEditingController(text: initialTokenOrUrl ?? '');
  SharedInvitePreview? preview;
  bool loading = false;
  bool joining = false;
  String? error;

  Future<void> runPreview(void Function(VoidCallback) setSheetState) async {
    final raw = inputCtrl.text.trim();
    if (raw.isEmpty) {
      setSheetState(() => error = 'Paste an invitation link first.');
      return;
    }
    setSheetState(() {
      loading = true;
      error = null;
    });
    final res = await accountService.previewSharedInvite(raw);
    setSheetState(() {
      loading = false;
      preview = res.ok ? res : null;
      error = res.ok ? null : (res.error ?? 'Invalid invitation link.');
    });
  }

  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) {
      bool triggeredInitial = false;
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          if (!triggeredInitial &&
              initialTokenOrUrl != null &&
              initialTokenOrUrl.trim().isNotEmpty) {
            triggeredInitial = true;
            unawaited(runPreview(setSheetState));
          }
          final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
          return ZenGlassContainer(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            blurSigma: 26,
            topBorderOnly: true,
            showShadow: true,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(22, 12, 22, 24 + bottomInset),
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
                    const SizedBox(height: 18),
                    Text(
                      'Join shared chat',
                      style: AppTheme.title3.copyWith(fontSize: 19),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Paste a one-time Zen invite link. Shared bottlenecks sync with the team while your focus tracker stays private.',
                      style: AppTheme.caption1.copyWith(
                        fontSize: 13,
                        height: 1.4,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      key: const Key('join_invite_input'),
                      controller: inputCtrl,
                      autocorrect: false,
                      style: AppTheme.callout,
                      decoration: const InputDecoration(
                        hintText: 'https://zen-focus-app.netlify.app/?invite=…',
                      ),
                      onSubmitted: (_) => runPreview(setSheetState),
                    ),
                    if (loading) ...[
                      const SizedBox(height: 16),
                      const Center(
                        child: CupertinoActivityIndicator(radius: 12),
                      ),
                    ],
                    if (preview != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: AppTheme.tertiarySystemBackground,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              preview!.chatName,
                              style: AppTheme.headline.copyWith(fontSize: 16),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Invited by ${preview!.ownerEmail} · ${preview!.bottleneckCount} shared ${preview!.bottleneckCount == 1 ? 'bottleneck' : 'bottlenecks'}',
                              style: AppTheme.caption1.copyWith(
                                color: AppTheme.labelSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (error != null) ...[
                      const SizedBox(height: 12),
                      Text(
                        error!,
                        style: AppTheme.caption1.copyWith(
                          color: AppTheme.systemRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    if (preview == null)
                      FilledButton(
                        key: const Key('preview_invite_button'),
                        onPressed:
                            loading ? null : () => runPreview(setSheetState),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.labelPrimary,
                          foregroundColor: AppTheme.systemBackground,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: const StadiumBorder(),
                        ),
                        child: const Text('Check link'),
                      )
                    else
                      FilledButton(
                        key: const Key('accept_invite_button'),
                        onPressed: joining
                            ? null
                            : () async {
                                var session = await accountService.getSession();
                                if (session == null) {
                                  if (!ctx.mounted) return;
                                  session = await showZenAccountAuthSheet(
                                    context: ctx,
                                    accountService: accountService,
                                  );
                                  if (session == null || !ctx.mounted) return;
                                }
                                setSheetState(() {
                                  joining = true;
                                  error = null;
                                });
                                final res = await accountService
                                    .acceptSharedInvite(preview!.token);
                                if (!ctx.mounted) return;
                                if (res.ok && res.localHabitId != null) {
                                  HapticFeedback.mediumImpact();
                                  Navigator.of(ctx).pop(res.localHabitId);
                                } else {
                                  setSheetState(() {
                                    joining = false;
                                    error = res.error ??
                                        'Could not join shared chat.';
                                  });
                                }
                              },
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.labelPrimary,
                          foregroundColor: AppTheme.systemBackground,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: const StadiumBorder(),
                        ),
                        child: joining
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: AppTheme.systemBackground,
                                ),
                              )
                            : Text('Join ${preview!.chatName}'),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
}

/// Admin sheet to edit which bottlenecks a specific joined member can see
/// or revoke their access completely.
Future<bool> showManageMemberAccessSheet({
  required BuildContext context,
  required AppDatabase db,
  required String habitId,
  required String spaceId,
  required SharedChatMember member,
  required List<BottleneckItem> activeBottlenecks,
}) async {
  final accountService = ZenAccountService(db: db);
  final selectedIds = Set<String>.from(member.allowedBottleneckIds);
  bool busy = false;
  String? error;

  final updated = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final maxListHeight = MediaQuery.of(ctx).size.height * 0.42;
          return ZenGlassContainer(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            blurSigma: 26,
            topBorderOnly: true,
            showShadow: true,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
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
                    const SizedBox(height: 18),
                    Text(
                      member.email,
                      style: AppTheme.title3.copyWith(fontSize: 17),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Select which bottlenecks this member can view and edit.',
                      style: AppTheme.caption1.copyWith(
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                    const SizedBox(height: 14),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxHeight: maxListHeight),
                      child: ListView.separated(
                        shrinkWrap: true,
                        itemCount: activeBottlenecks.length,
                        separatorBuilder: (_, __) => Divider(
                          height: 1,
                          thickness: 0.5,
                          color: AppTheme.isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                        ),
                        itemBuilder: (_, idx) {
                          final bn = activeBottlenecks[idx];
                          final checked = selectedIds.contains(bn.id);
                          return InkWell(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setSheetState(() {
                                if (checked) {
                                  selectedIds.remove(bn.id);
                                } else {
                                  selectedIds.add(bn.id);
                                }
                              });
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              child: Row(
                                children: [
                                  Icon(
                                    checked
                                        ? CupertinoIcons
                                            .check_mark_circled_solid
                                        : CupertinoIcons.circle,
                                    size: 19,
                                    color: checked
                                        ? AppTheme.labelPrimary
                                        : AppTheme.labelSecondary,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      bn.title,
                                      style: AppTheme.body.copyWith(
                                        fontSize: 14.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        error!,
                        style: AppTheme.caption1.copyWith(
                          color: AppTheme.systemRed,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: busy
                          ? null
                          : () async {
                              setSheetState(() {
                                busy = true;
                                error = null;
                              });
                              final res =
                                  await accountService.updateMemberAccess(
                                habitId: habitId,
                                spaceId: spaceId,
                                memberUserId: member.userId,
                                allowedBottleneckIds: selectedIds.toList(),
                              );
                              if (!ctx.mounted) return;
                              if (res.ok) {
                                Navigator.of(ctx).pop(true);
                              } else {
                                setSheetState(() {
                                  busy = false;
                                  error = res.error ?? 'Could not save access.';
                                });
                              }
                            },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.labelPrimary,
                        foregroundColor: AppTheme.systemBackground,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: const StadiumBorder(),
                      ),
                      child: Text('Save access (${selectedIds.length})'),
                    ),
                    const SizedBox(height: 10),
                    TextButton(
                      onPressed: busy
                          ? null
                          : () async {
                              setSheetState(() {
                                busy = true;
                                error = null;
                              });
                              final res =
                                  await accountService.updateMemberAccess(
                                habitId: habitId,
                                spaceId: spaceId,
                                memberUserId: member.userId,
                                remove: true,
                              );
                              if (!ctx.mounted) return;
                              if (res.ok) {
                                Navigator.of(ctx).pop(true);
                              } else {
                                setSheetState(() {
                                  busy = false;
                                  error =
                                      res.error ?? 'Could not remove member.';
                                });
                              }
                            },
                      child: Text(
                        'Remove member',
                        style: AppTheme.caption1.copyWith(
                          fontFamily: AppTheme.headingFont,
                          fontWeight: FontWeight.w500,
                          fontSize: 13.5,
                          color: AppTheme.systemRed,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      );
    },
  );
  return updated == true;
}
