import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/app_update_service.dart';
import 'package:habit_chats/data/services/bottleneck_media_service.dart';
import 'package:habit_chats/data/services/export_import_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/screens/archived_bottlenecks_screen.dart';
import 'package:habit_chats/ui/widgets/account_auth_sheet.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/shared_invite_sheet.dart';
import 'package:habit_chats/ui/widgets/update_dialog.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Settings screen designed in Google's Material 3 Expressive (Android 16 Pixel)
/// design language: collapsing large app bar, segmented 24dp/4dp tonal card
/// stacks without hairlines, circular tonal icon badges, and two-line rows.
class SettingsScreen extends StatefulWidget {
  final AppDatabase db;
  final GoogleCalendarService calendarService;

  const SettingsScreen({
    super.key,
    required this.db,
    required this.calendarService,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<Habit> _topHabits = [];
  ZenAccountSession? _accountSession;
  String? _lastAccountSyncIso;
  String? _googleEmail;
  int _dailyTargetMinutes = 240;
  String? _headerImagePath;
  String _headerLabel = '';
  bool _busy = false;
  String? _statusMessage;
  String _installedVersion = AppUpdateService.currentVersionFallback;

  late final ZenAccountService _accountService;
  late final AppUpdateService _updateService;

  @override
  void initState() {
    super.initState();
    _accountService = ZenAccountService(db: widget.db);
    _updateService = AppUpdateService();
    _loadState();
    unawaited(_loadInstalledVersion());
  }

  Future<void> _loadInstalledVersion() async {
    final installedVer = await AppUpdateService.getInstalledVersion();
    if (mounted && installedVer != _installedVersion) {
      setState(() => _installedVersion = installedVer);
    }
  }

  Future<void> _loadState() async {
    final habits = await widget.db.getTopLevelHabits();
    final session = await _accountService.getSession();
    final lastSync = await _accountService.getLastSyncedIso();
    final email = await widget.calendarService.getPersistedAccountEmail();
    final dailyTarget = await widget.db.getDailyZenTargetMinutes();
    final headerImg = await widget.db.getSetting('settings_header_image_path');
    final headerLbl = await widget.db.getSetting('settings_header_label');

    if (mounted) {
      setState(() {
        _topHabits = habits;
        _accountSession = session;
        _lastAccountSyncIso = lastSync;
        _googleEmail = email;
        _dailyTargetMinutes = dailyTarget;
        _headerImagePath =
            (headerImg != null && headerImg.trim().isNotEmpty) ? headerImg.trim() : null;
        _headerLabel = (headerLbl ?? '').trim();
      });
    }
  }

  Future<void> _openEditHeaderButtonSheet() async {
    HapticFeedback.selectionClick();
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      builder: (ctx) {
        final hasCustom =
            _headerImagePath != null || _headerLabel.trim().isNotEmpty;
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
                  const SizedBox(height: 16),
                  InkWell(
                    key: const Key('settings_emblem_change_image'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(ctx).pop('image'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 14,
                      ),
                      child: Text(
                        'Change image',
                        style: AppTheme.body.copyWith(fontSize: 15.5),
                      ),
                    ),
                  ),
                  InkWell(
                    key: const Key('settings_emblem_edit_label'),
                    borderRadius: BorderRadius.circular(12),
                    onTap: () => Navigator.of(ctx).pop('label'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 4,
                        vertical: 14,
                      ),
                      child: Text(
                        _headerLabel.isEmpty ? 'Add name' : 'Edit name',
                        style: AppTheme.body.copyWith(fontSize: 15.5),
                      ),
                    ),
                  ),
                  if (hasCustom)
                    InkWell(
                      key: const Key('settings_emblem_reset'),
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => Navigator.of(ctx).pop('reset'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 14,
                        ),
                        child: Text(
                          'Reset to default',
                          style: AppTheme.body.copyWith(
                            fontSize: 15.5,
                            color: AppTheme.systemRed,
                          ),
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

    if (!mounted || action == null) return;
    if (action == 'image') {
      final picked = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
      );
      final srcPath = picked?.files.firstOrNull?.path;
      if (srcPath != null && srcPath.isNotEmpty) {
        final saved = await BottleneckMediaService.persistPhotoFromPath(srcPath);
        if (saved != null) {
          await widget.db.setSetting('settings_header_image_path', saved);
          if (mounted) setState(() => _headerImagePath = saved);
        }
      }
    } else if (action == 'label') {
      final ctrl = TextEditingController(text: _headerLabel);
      final updated = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        barrierColor: Colors.black.withValues(alpha: 0.45),
        builder: (ctx) {
          final bottom = MediaQuery.of(ctx).viewInsets.bottom;
          return ZenGlassContainer(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            blurSigma: 26,
            topBorderOnly: true,
            showShadow: true,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(22, 18, 22, 22 + bottom),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Name', style: AppTheme.title3),
                    const SizedBox(height: 12),
                    TextField(
                      controller: ctrl,
                      autofocus: true,
                      textCapitalization: TextCapitalization.words,
                      style: AppTheme.body.copyWith(fontSize: 16),
                      decoration: const InputDecoration(
                        hintText: 'Your name or title…',
                      ),
                    ),
                    const SizedBox(height: 16),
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
                          onPressed: () =>
                              Navigator.of(ctx).pop(ctrl.text.trim()),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.labelPrimary,
                            foregroundColor: AppTheme.systemBackground,
                            shape: const StadiumBorder(),
                          ),
                          child: Text(
                            'Save',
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
        },
      );
      ctrl.dispose();
      if (updated != null && mounted) {
        await widget.db.setSetting('settings_header_label', updated);
        setState(() => _headerLabel = updated);
      }
    } else if (action == 'reset') {
      await widget.db.deleteSetting('settings_header_image_path');
      await widget.db.deleteSetting('settings_header_label');
      if (mounted) {
        setState(() {
          _headerImagePath = null;
          _headerLabel = '';
        });
      }
    }
  }

  Widget _buildEditableHeaderButton() {
    final hasLocalFile = _headerImagePath != null &&
        _headerImagePath!.isNotEmpty &&
        File(_headerImagePath!).existsSync();
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ZenPressable(
            key: const Key('settings_editable_emblem_button'),
            pressedScale: 0.94,
            onTap: _openEditHeaderButtonSheet,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: AppTheme.isDark
                          ? Colors.white.withValues(alpha: 0.14)
                          : Colors.black.withValues(alpha: 0.10),
                      width: 0.8,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(23.2),
                    child: hasLocalFile
                        ? Image.file(
                            File(_headerImagePath!),
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                          )
                        : Image.asset(
                            'assets/images/zen_settings_emblem.png',
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                            filterQuality: FilterQuality.high,
                          ),
                  ),
                ),
                Positioned(
                  right: -4,
                  bottom: -4,
                  child: Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: AppTheme.tertiarySystemBackground,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.systemBackground,
                        width: 2,
                      ),
                    ),
                    child: Icon(
                      CupertinoIcons.pencil,
                      size: 11.5,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_headerLabel.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              _headerLabel,
              style: AppTheme.headline.copyWith(
                fontSize: 15.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleAccountSignIn() async {
    final session = await showZenAccountAuthSheet(
      context: context,
      accountService: _accountService,
    );
    if (session != null) {
      await _loadState();
      if (mounted) {
        setState(() {
          _statusMessage = 'Signed in as ${session.email}. Syncing across devices.';
        });
      }
      await _handleAccountSyncNow(silent: true);
    }
  }

  Future<void> _handleAccountSignOut() async {
    await _accountService.signOut();
    await _loadState();
    if (mounted) {
      setState(() {
        _statusMessage = 'Signed out. Your local data remains safely on this device.';
      });
    }
  }

  Future<void> _handleAccountSyncNow({bool silent = false}) async {
    if (_accountSession == null) {
      await _handleAccountSignIn();
      return;
    }
    if (!silent) {
      setState(() {
        _busy = true;
        _statusMessage = null;
      });
    }
    try {
      final res = await _accountService.syncNow();
      await _loadState();
      if (mounted && !silent) {
        setState(() {
          _statusMessage = res.synced
              ? 'Synced across Android, iOS & Web.'
              : (res.error ?? 'Could not sync right now.');
        });
      }
    } finally {
      if (mounted && !silent) setState(() => _busy = false);
    }
  }

  Future<void> _handleConnectCalendar() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final email = await widget.calendarService.signInAndSetupLedger();
      await _loadState();
      if (mounted) {
        setState(() {
          _statusMessage = email != null
              ? 'Connected to Google Calendar ($email).'
              : 'Calendar permission was not granted.';
        });
      }
    } catch (e) {
      if (mounted) {
        final msg = e.toString().replaceFirst('Bad state: ', '');
        setState(() {
          _statusMessage = msg.isNotEmpty
              ? msg
              : 'Could not connect to Google Calendar.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handleDisconnectCalendar() async {
    await widget.calendarService.signOut();
    await _loadState();
    if (mounted) {
      setState(() {
        _statusMessage = 'Disconnected from Google Calendar.';
      });
    }
  }

  Future<void> _handleEditChat(Habit habit) async {
    final res = await showChatEditorSheet(
      context: context,
      db: widget.db,
      existingHabit: habit,
    );
    if (res != null && (res.saved || res.deleted)) {
      await _loadState();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_accountService.syncNow());
    }
  }

  Future<void> _handleAddChat() async {
    final res = await showChatEditorSheet(
      context: context,
      db: widget.db,
    );
    if (res != null && res.saved) {
      await _loadState();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      unawaited(_accountService.syncNow());
    }
  }

  Future<void> _handleCheckForUpdates() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final info = await _updateService.checkForUpdate();
      if (!mounted) return;
      if (info != null) {
        await showAppUpdateSheet(
          context: context,
          info: info,
          updateService: _updateService,
        );
      } else {
        setState(() {
          _statusMessage = '${AppBrand.appName} $_installedVersion is up to date.';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleSendFeedback() async {
    const categories = ['Bug', 'Feature idea', 'Design', 'Other'];
    String selectedCategory = categories.first;
    final messageCtrl = TextEditingController();
    final emailCtrl = TextEditingController(
      text: _accountSession?.email ?? '',
    );

    final payload = await showModalBottomSheet<({String cat, String msg, String email})>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppTheme.systemBackground,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final bottomInset = MediaQuery.of(ctx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(22, 12, 22, 22 + bottomInset),
              child: SafeArea(
                top: false,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                            color: AppTheme.separator,
                            borderRadius: BorderRadius.circular(100),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: Text('Send feedback', style: AppTheme.title2),
                          ),
                          FilledButton(
                            key: const Key('feedback_send_button'),
                            onPressed: () {
                              final body = messageCtrl.text.trim();
                              if (body.isEmpty) return;
                              Navigator.of(ctx).pop((
                                cat: selectedCategory,
                                msg: body,
                                email: emailCtrl.text.trim(),
                              ));
                            },
                            style: FilledButton.styleFrom(
                              backgroundColor: AppTheme.labelPrimary,
                              foregroundColor: AppTheme.systemBackground,
                              shape: const StadiumBorder(),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 10,
                              ),
                            ),
                            child: Text(
                              'Send',
                              style: AppTheme.headline.copyWith(
                                fontSize: 14,
                                color: AppTheme.systemBackground,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: categories.map((cat) {
                          final selected = cat == selectedCategory;
                          return GestureDetector(
                            onTap: () =>
                                setSheetState(() => selectedCategory = cat),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? AppTheme.labelPrimary
                                    : AppTheme.secondarySystemBackground,
                                borderRadius: BorderRadius.circular(100),
                                border: Border.all(
                                  color: selected
                                      ? AppTheme.labelPrimary
                                      : AppTheme.cardBorder,
                                ),
                              ),
                              child: Text(
                                cat,
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 13,
                                  fontFamily: selected
                                      ? AppTheme.headingFont
                                      : AppTheme.bodyFont,
                                  fontWeight: selected
                                      ? FontWeight.w500
                                      : FontWeight.w400,
                                  color: selected
                                      ? AppTheme.systemBackground
                                      : AppTheme.labelPrimary,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('feedback_email_input'),
                        controller: emailCtrl,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        style: AppTheme.callout,
                        decoration: const InputDecoration(
                          hintText: 'Your email (optional, for a reply)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('feedback_message_input'),
                        controller: messageCtrl,
                        autofocus: true,
                        minLines: 4,
                        maxLines: 6,
                        textCapitalization: TextCapitalization.sentences,
                        style: AppTheme.callout,
                        decoration: const InputDecoration(
                          hintText: 'Share what feels good or what should improve…',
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

    if (payload == null) return;

    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final res = await _accountService.submitFeedback(
        category: payload.cat,
        message: payload.msg,
        emailOverride: payload.email,
        appVersion: _installedVersion,
      );
      if (mounted) {
        setState(() {
          _statusMessage = res.sent
              ? 'Sent. Thank you for helping shape Zen.'
              : (res.error ?? 'Could not send feedback right now.');
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handleExportJson() async {
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      await widget.db.reconcileExpiredTimedSessions();
      try {
        await _accountService.syncNow().timeout(const Duration(seconds: 6));
      } catch (_) {}

      final snap = await ExportImportService.exportSnapshot(widget.db);
      final jsonStr = snap.json;

      final now = DateTime.now();
      final stamp = '${now.year.toString().padLeft(4, '0')}-'
          '${now.month.toString().padLeft(2, '0')}-'
          '${now.day.toString().padLeft(2, '0')}_'
          '${now.hour.toString().padLeft(2, '0')}'
          '${now.minute.toString().padLeft(2, '0')}'
          '${now.second.toString().padLeft(2, '0')}';
      final fileName = 'zen_backup_$stamp.json';

      String? savedPath;
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final exportsDir = Directory(p.join(docsDir.path, 'exports'));
        if (!exportsDir.existsSync()) {
          await exportsDir.create(recursive: true);
        }
        try {
          for (final entity in exportsDir.listSync()) {
            if (entity is File && entity.path.endsWith('.json')) {
              await entity.delete();
            }
          }
        } catch (_) {}
        savedPath = p.join(exportsDir.path, fileName);
        await File(savedPath).writeAsString(jsonStr, flush: true);
      } catch (_) {}

      bool copiedCompact = false;
      try {
        final compact = ExportImportService.encodeCompactBackup(jsonStr);
        await Clipboard.setData(ClipboardData(text: compact));
        copiedCompact = true;
      } catch (_) {}

      if (savedPath != null && File(savedPath).existsSync()) {
        try {
          await Share.shareXFiles(
            [
              XFile(
                savedPath,
                mimeType: 'application/json',
                name: fileName,
              ),
            ],
            subject: 'Zen Backup ($stamp)',
          );
        } catch (_) {}
      }
      if (mounted) {
        final rangeText = snap.latestDataDate != null
            ? 'up to ${snap.latestDataDate} · ${snap.sessionCount} sessions · ${snap.bottleneckCount} bottlenecks'
            : '${snap.habitCount} chats';
        final msg = copiedCompact
            ? 'Exported $fileName ($rangeText). Share/save the file, or tap "Paste from clipboard" in the other app.'
            : 'Exported $fileName ($rangeText). Share or save the .json file to import it.';
        setState(() {
          _busy = false;
          _statusMessage = msg;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _statusMessage = 'Export failed: $e';
        });
      }
    } finally {
      if (mounted && _busy) {
        setState(() => _busy = false);
      }
    }
  }

  Future<void> _handleImportJson() async {
    final textCtrl = TextEditingController();
    String? pickedPayload;
    String? pickedSourceLabel;
    ImportSummary? preview;
    String? inlineError;
    bool loadingFile = false;

    final jsonString = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          void applyLoaded(String raw, String sourceLabel) {
            if (!ctx.mounted) return;
            try {
              final parsed = ExportImportService.parseAndPreview(raw);
              setDialogState(() {
                pickedPayload = raw;
                pickedSourceLabel = sourceLabel;
                preview = parsed;
                inlineError = null;
                loadingFile = false;
              });
            } catch (e) {
              setDialogState(() {
                pickedPayload = null;
                pickedSourceLabel = null;
                preview = null;
                inlineError = e
                    .toString()
                    .replaceFirst('FormatException: ', '')
                    .replaceFirst('Bad state: ', '');
                loadingFile = false;
              });
            }
          }

          return AlertDialog(
            backgroundColor: AppTheme.secondarySystemBackground,
            surfaceTintColor: Colors.transparent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
            title: Text('Import Zen Backup', style: AppTheme.title3),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Choose your exported .json file (recommended) or paste a backup from clipboard.',
                      style: AppTheme.subheadline,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.tonalIcon(
                          key: const Key('import_pick_file_button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.tertiarySystemBackground,
                            foregroundColor: AppTheme.labelPrimary,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: loadingFile
                              ? null
                              : () async {
                                  setDialogState(() {
                                    loadingFile = true;
                                    inlineError = null;
                                  });
                                  try {
                                    final result =
                                        await FilePicker.platform.pickFiles(
                                      type: FileType.any,
                                      withData: true,
                                    );
                                    if (!ctx.mounted) return;
                                    if (result == null ||
                                        result.files.isEmpty) {
                                      setDialogState(() => loadingFile = false);
                                      return;
                                    }
                                    final picked = result.files.single;
                                    String content;
                                    if (picked.bytes != null) {
                                      content = utf8.decode(
                                        picked.bytes!,
                                        allowMalformed: false,
                                      );
                                    } else if (picked.path != null) {
                                      content = await File(picked.path!)
                                          .readAsString();
                                    } else {
                                      throw const FormatException(
                                        'Could not read the selected file.',
                                      );
                                    }
                                    applyLoaded(content, picked.name);
                                  } catch (e) {
                                    if (!ctx.mounted) return;
                                    setDialogState(() {
                                      loadingFile = false;
                                      inlineError = e
                                          .toString()
                                          .replaceFirst('FormatException: ', '')
                                          .replaceFirst('Bad state: ', '');
                                    });
                                  }
                                },
                          icon: loadingFile
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.folder_open_rounded, size: 18),
                          label: Text(
                            'Choose .json file',
                            style: AppTheme.headline.copyWith(fontSize: 14),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          key: const Key('import_paste_clipboard_button'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppTheme.tertiarySystemBackground,
                            foregroundColor: AppTheme.labelPrimary,
                            shape: const StadiumBorder(),
                          ),
                          onPressed: loadingFile
                              ? null
                              : () async {
                                  final data = await Clipboard.getData(
                                    Clipboard.kTextPlain,
                                  );
                                  if (!ctx.mounted) return;
                                  final text = data?.text ?? '';
                                  if (text.trim().isEmpty) {
                                    setDialogState(() {
                                      inlineError = 'Clipboard is empty.';
                                    });
                                    return;
                                  }
                                  applyLoaded(text, 'Clipboard');
                                },
                          icon: const Icon(Icons.content_paste_rounded, size: 17),
                          label: Text(
                            'Paste from clipboard',
                            style: AppTheme.headline.copyWith(fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    if (preview != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.systemGreen.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.systemGreen.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Loaded from ${pickedSourceLabel ?? 'backup'}',
                              style: AppTheme.headline.copyWith(
                                fontSize: 13.5,
                                color: AppTheme.labelPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              preview!.shortSummary,
                              style: AppTheme.caption1.copyWith(
                                fontSize: 12.5,
                                color: AppTheme.labelPrimary,
                              ),
                            ),
                            if (preview!.latestDataDate != null) ...[
                              const SizedBox(height: 2),
                              Text(
                                '${preview!.earliestDataDate ?? ''} → ${preview!.latestDataDate}'
                                '${preview!.milestoneCount > 0 ? ' · ${preview!.milestoneCount} deadlines' : ''}',
                                style: AppTheme.caption2.copyWith(
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    if (inlineError != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.systemRed.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.systemRed.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          inlineError!,
                          style: AppTheme.caption1.copyWith(
                            fontSize: 12.5,
                            color: AppTheme.systemRed,
                          ),
                        ),
                      ),
                    ],
                    if (pickedPayload == null) ...[
                      const SizedBox(height: 12),
                      TextField(
                        key: const Key('import_json_textfield'),
                        controller: textCtrl,
                        maxLines: 3,
                        style: AppTheme.caption2.copyWith(
                          color: AppTheme.labelPrimary,
                        ),
                        decoration: const InputDecoration(
                          hintText: 'Or paste short JSON directly…',
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(null),
                child: Text(
                  'Cancel',
                  style: AppTheme.footnote.copyWith(
                    color: AppTheme.labelSecondary,
                  ),
                ),
              ),
              FilledButton(
                key: const Key('confirm_import_json_button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.labelPrimary,
                  foregroundColor: AppTheme.systemBackground,
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                ),
                onPressed: () {
                  final raw = pickedPayload ?? textCtrl.text.trim();
                  if (raw.isEmpty) {
                    setDialogState(() {
                      inlineError =
                          'Choose a .json file or paste a backup first.';
                    });
                    return;
                  }
                  Navigator.of(ctx).pop(raw);
                },
                child: Text(
                  'Import',
                  style: AppTheme.headline.copyWith(
                    fontSize: 14,
                    color: AppTheme.systemBackground,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (jsonString == null || jsonString.isEmpty) return;

    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      // Cancel any currently running session notifications/alarms before replacing DB.
      final existingHabits = await widget.db.getTopLevelHabits();
      for (final h in existingHabits) {
        final active = await widget.db.getActiveOrKeepGoingSession(h.id);
        if (active != null) {
          await NotificationService.instance
              .cancelSessionNotification(active.id);
        }
      }
      final summary = await ExportImportService.importFromJson(
        widget.db,
        jsonString,
        replaceExisting: true,
        stripPersonalSyncSettings: true,
      );
      await _loadState();
      unawaited(ZenWidgetService.syncFromDatabase(widget.db));
      if (_accountSession != null) {
        unawaited(_accountService.syncNow());
      }
      final msg = 'Restored ${summary.shortSummary}.';
      if (mounted) {
        setState(() => _statusMessage = msg);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } catch (e) {
      final cleanError = e
          .toString()
          .replaceFirst('FormatException: ', '')
          .replaceFirst('Bad state: ', '');
      if (mounted) {
        setState(() => _statusMessage = 'Import failed: $cleanError');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Import failed: $cleanError',
              style: const TextStyle(color: Colors.white),
            ),
            backgroundColor: const Color(0xFFB91C1C),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 6),
          ),
        );
        await showDialog<void>(
          context: context,
          builder: (errCtx) => AlertDialog(
            backgroundColor: AppTheme.secondarySystemBackground,
            surfaceTintColor: Colors.transparent,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: Text('Import failed', style: AppTheme.title3),
            content: Text(cleanError, style: AppTheme.callout),
            actions: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.labelPrimary,
                  foregroundColor: AppTheme.systemBackground,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.of(errCtx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isCalendarConnected =
        _googleEmail != null && _googleEmail!.isNotEmpty;
    final isSignedIn = _accountSession != null;

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Row 8 Lineless top bar: chevron-only back | Settings | version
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
                        icon: Icon(
                          CupertinoIcons.chevron_back,
                          size: 21,
                          color: AppTheme.labelPrimary,
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                      Expanded(
                        child: Text(
                          'Settings',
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
                        child: Text(
                          _installedVersion,
                          textAlign: TextAlign.right,
                          style: AppTheme.caption1.copyWith(
                            fontSize: 12.5,
                            color: AppTheme.labelSecondary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics(),
              ),
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 56),
              children: [
                if (_statusMessage != null) ...[
                  ZenGlassContainer(
                    borderRadius: BorderRadius.circular(16),
                    blurSigma: 16,
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: AppTheme.footnote.copyWith(
                              color: AppTheme.labelPrimary,
                              height: 1.4,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            CupertinoIcons.xmark,
                            size: 15,
                            color: AppTheme.labelSecondary,
                          ),
                          onPressed: () =>
                              setState(() => _statusMessage = null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                ],

                // 0. Editable profile emblem button at the very top of Settings
                _buildEditableHeaderButton(),
                const SizedBox(height: 30),

                // 1. Account & Sync
                _M3SettingsGroup(
                  title: 'Account',
                  footer:
                      'Sign in to sync chats, bottlenecks, and stats with zen-focus-app.netlify.app.',
                  children: [
                    _M3SettingsTile(
                      key: const Key('settings_account_button'),
                      title: isSignedIn ? 'Zen Account' : 'Sign in to Zen',
                      subtitle: isSignedIn
                          ? _accountSession!.email
                          : 'Sync across Android, iOS & Web',
                      onTap: _busy
                          ? null
                          : (isSignedIn
                              ? _handleAccountSignOut
                              : _handleAccountSignIn),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isSignedIn) ...[
                            Container(
                              width: 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color: AppTheme.systemGreen,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            isSignedIn ? 'Sign out' : 'Sign in',
                            style: AppTheme.body.copyWith(
                              fontSize: 15,
                              color: isSignedIn
                                  ? AppTheme.systemRed
                                  : AppTheme.labelPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isSignedIn)
                      _M3SettingsTile(
                        key: const Key('settings_account_sync_now'),
                        title: 'Sync now',
                        subtitle: _lastAccountSyncIso != null
                            ? 'Active two-way sync enabled'
                            : 'Tap to sync with Web & iOS',
                        onTap: _busy ? null : () => _handleAccountSyncNow(),
                        trailing: Icon(
                          CupertinoIcons.chevron_right,
                          size: 15,
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 36),

                // 2. Google Calendar
                _M3SettingsGroup(
                  title: 'Google Calendar',
                  footer:
                      'Focus blocks sync directly into Google Calendar in each chat\'s color.',
                  children: [
                    _M3SettingsTile(
                      key: const Key('connect_calendar_button'),
                      title: isCalendarConnected
                          ? 'Google Calendar'
                          : 'Connect Google Calendar',
                      subtitle: _googleEmail ?? 'Tap to allow calendar access',
                      onTap: _busy
                          ? null
                          : (isCalendarConnected
                              ? _handleDisconnectCalendar
                              : _handleConnectCalendar),
                      trailing: Text(
                        isCalendarConnected ? 'Disconnect' : 'Connect',
                        style: AppTheme.body.copyWith(
                          fontSize: 15,
                          color: isCalendarConnected
                              ? AppTheme.systemRed
                              : AppTheme.labelPrimary,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 3. Chats (NO "5 active" label!)
                _M3SettingsGroup(
                  title: 'Chats',
                  children: [
                    ..._topHabits.map((habit) {
                      final colorSpec =
                          GoogleCalendarColors.byId(habit.calendarColorId);
                      return _M3SettingsTile(
                        leadingWidget: Container(
                          width: 11,
                          height: 11,
                          decoration: BoxDecoration(
                            color: colorSpec.color,
                            shape: BoxShape.circle,
                          ),
                        ),
                        title: habit.name,
                        subtitle: '${habit.goal} ${habit.goalUnit}/day',
                        onTap: () => _handleEditChat(habit),
                        trailing: Icon(
                          CupertinoIcons.chevron_right,
                          size: 15,
                          color: AppTheme.labelSecondary,
                        ),
                      );
                    }),
                    _M3SettingsTile(
                      key: const Key('settings_add_chat_button'),
                      title: 'Add new chat',
                      subtitle: 'Create a custom focus chat',
                      onTap: _handleAddChat,
                      trailing: Icon(
                        CupertinoIcons.plus,
                        size: 16,
                        color: AppTheme.labelPrimary,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_join_shared_button'),
                      title: 'Join shared chat',
                      subtitle: 'Paste a one-time invitation link',
                      onTap: () async {
                        final joinedHabitId = await showJoinSharedChatSheet(
                          context: context,
                          db: widget.db,
                        );
                        if (joinedHabitId != null && mounted) {
                          await _loadState();
                          setState(() {
                            _statusMessage = 'Joined shared chat cleanly.';
                          });
                        }
                      },
                      trailing: Icon(
                        CupertinoIcons.link,
                        size: 15.5,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 4. Archive
                _M3SettingsGroup(
                  title: 'Archive',
                  children: [
                    _M3SettingsTile(
                      key: const Key('settings_archive_button'),
                      title: 'Archived bottlenecks',
                      onTap: () async {
                        await Navigator.of(context).push(
                          CupertinoPageRoute(
                            builder: (_) => ArchivedBottlenecksScreen(
                              db: widget.db,
                            ),
                          ),
                        );
                        await _loadState();
                      },
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 5. Backup & restore
                _M3SettingsGroup(
                  title: 'Backup',
                  children: [
                    _M3SettingsTile(
                      key: const Key('export_json_button'),
                      title: 'Export all data as JSON',
                      subtitle: 'Save, copy, or share a complete backup',
                      onTap: _busy ? null : _handleExportJson,
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('import_json_button'),
                      title: 'Import from JSON',
                      subtitle: 'Restore chats, sessions, and bottlenecks',
                      onTap: _busy ? null : _handleImportJson,
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 5. Accessibility (Global Text Scale Slider)
                _M3SettingsGroup(
                  title: 'Accessibility',
                  children: [
                    ValueListenableBuilder<double>(
                      valueListenable: AppTheme.textScaleNotifier,
                      builder: (context, scale, _) {
                        const stops = [0.85, 0.92, 1.0, 1.1, 1.2, 1.3];
                        int closest = 2;
                        double bestDiff = 999;
                        for (int i = 0; i < stops.length; i++) {
                          final d = (stops[i] - scale).abs();
                          if (d < bestDiff) {
                            bestDiff = d;
                            closest = i;
                          }
                        }
                        final pct = (stops[closest] * 100).round();
                        return Padding(
                          key: const Key('settings_accessibility_text_scale'),
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Text size',
                                      style: AppTheme.body.copyWith(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    pct == 100 ? 'Default (100%)' : '$pct%',
                                    style: AppTheme.subheadline.copyWith(
                                      fontSize: 14.5,
                                      color: AppTheme.labelSecondary,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Text(
                                    'A',
                                    style: AppTheme.body.copyWith(
                                      fontSize: 13,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                  Expanded(
                                    child: SliderTheme(
                                      data: SliderTheme.of(context).copyWith(
                                        activeTrackColor: AppTheme.labelPrimary,
                                        inactiveTrackColor:
                                            AppTheme.quaternarySystemFill,
                                        thumbColor: AppTheme.labelPrimary,
                                        overlayColor: AppTheme.labelPrimary
                                            .withValues(alpha: 0.14),
                                        trackHeight: 3,
                                        thumbShape: const RoundSliderThumbShape(
                                          enabledThumbRadius: 8,
                                        ),
                                      ),
                                      child: Slider(
                                        key: const Key(
                                          'settings_text_scale_slider',
                                        ),
                                        value: closest.toDouble(),
                                        min: 0,
                                        max: (stops.length - 1).toDouble(),
                                        divisions: stops.length - 1,
                                        onChanged: (idxVal) {
                                          final nextScale =
                                              stops[idxVal.round()];
                                          HapticFeedback.selectionClick();
                                          AppTheme.setTextScale(nextScale);
                                          unawaited(
                                            widget.db.setSetting(
                                              AppTheme.textScaleSettingKey,
                                              nextScale.toStringAsFixed(2),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ),
                                  Text(
                                    'A',
                                    style: AppTheme.body.copyWith(
                                      fontSize: 21,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.labelPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 36),

                // 6. About
                _M3SettingsGroup(
                  title: 'About',
                  children: [
                    _M3SettingsTile(
                      key: const Key('settings_daily_target_tile'),
                      title: 'Daily focus target',
                      subtitle:
                          '${(_dailyTargetMinutes / 60).toStringAsFixed(_dailyTargetMinutes % 60 == 0 ? 0 : 1)} hr / day',
                      onTap: () async {
                        const options = [120, 180, 240, 300, 360];
                        final next = options[
                            (options.indexOf(_dailyTargetMinutes) + 1) %
                                options.length];
                        await widget.db.setDailyZenTargetMinutes(next);
                        if (mounted) {
                          setState(() => _dailyTargetMinutes = next);
                        }
                      },
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_app_version_tile'),
                      title: 'App version',
                      subtitle: '${AppBrand.appName} $_installedVersion',
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_check_updates_button'),
                      title: 'Check for updates',
                      onTap: _busy ? null : _handleCheckForUpdates,
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_send_feedback_button'),
                      title: 'Send feedback',
                      onTap: _busy ? null : _handleSendFeedback,
                      trailing: Icon(
                        CupertinoIcons.chevron_right,
                        size: 15,
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                Center(
                  child: Text(
                    '${AppBrand.appName} · Live consciously, not mindlessly',
                    style: AppTheme.caption1.copyWith(
                      fontSize: 12.5,
                      color: AppTheme.labelSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _M3SettingsGroup extends StatelessWidget {
  final String title;
  final String? footer;
  final List<Widget> children;

  const _M3SettingsGroup({
    required this.title,
    this.footer,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            title,
            style: AppTheme.subheadline.copyWith(
              fontFamily: AppTheme.headingFont,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: AppTheme.labelSecondary,
            ),
          ),
        ),
        for (int i = 0; i < children.length; i++) ...[
          children[i],
          if (i < children.length - 1) const SizedBox(height: 4),
        ],
        if (footer != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              footer!,
              style: AppTheme.subheadline.copyWith(
                fontSize: 14,
                height: 1.42,
                color: AppTheme.labelSecondary,
              ),
            ),
          ),
      ],
    );
  }
}

class _M3SettingsTile extends StatelessWidget {
  final Widget? leadingWidget;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _M3SettingsTile({
    super.key,
    this.leadingWidget,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          if (leadingWidget != null) ...[
            leadingWidget!,
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.body.copyWith(
                    fontSize: 17,
                    fontWeight: FontWeight.w400,
                    height: 1.28,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 3),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.subheadline.copyWith(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w400,
                      color: AppTheme.labelSecondary,
                      height: 1.32,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: 12),
            trailing!,
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: Colors.transparent,
        highlightColor: AppTheme.separator.withValues(alpha: 0.35),
        child: content,
      ),
    );
  }
}
