import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/services/app_update_service.dart';
import 'package:habit_chats/data/services/export_import_service.dart';
import 'package:habit_chats/data/services/google_calendar_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/data/services/zen_widget_service.dart';
import 'package:habit_chats/ui/widgets/account_auth_sheet.dart';
import 'package:habit_chats/ui/widgets/chat_editor_sheet.dart';
import 'package:habit_chats/ui/widgets/update_dialog.dart';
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
  String? _calendarId;
  String? _calendarName;
  int _pendingSyncCount = 0;
  int _dailyTargetMinutes = 240;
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
    final calId = await widget.calendarService.getPersistedLedgerCalendarId();
    final calName =
        await widget.calendarService.getPersistedLedgerCalendarName();
    final pending = await widget.db.getPendingCalendarLinks();
    final dailyTarget = await widget.db.getDailyZenTargetMinutes();

    if (mounted) {
      setState(() {
        _topHabits = habits;
        _accountSession = session;
        _lastAccountSyncIso = lastSync;
        _googleEmail = email;
        _calendarId = calId;
        _calendarName = calName;
        _pendingSyncCount = pending.length;
        _dailyTargetMinutes = dailyTarget;
      });
    }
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

  Future<void> _handlePickCalendar() async {
    if (_googleEmail == null) {
      await _handleConnectCalendar();
      return;
    }
    setState(() => _busy = true);
    List<RemoteCalendarInfo> calendars = const [];
    try {
      calendars = await widget.calendarService.listAvailableCalendars();
    } catch (_) {
      calendars = const [];
    } finally {
      if (mounted) setState(() => _busy = false);
    }

    if (!mounted) return;
    if (calendars.isEmpty) {
      setState(() {
        _statusMessage = 'No writable calendars found on this device.';
      });
      return;
    }

    final chosen = await showModalBottomSheet<RemoteCalendarInfo>(
      context: context,
      backgroundColor: AppTheme.secondarySystemBackground,
      barrierColor: Colors.black.withValues(alpha: 0.45),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 32,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppTheme.quaternarySystemFill,
                      borderRadius: BorderRadius.circular(100),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text('Choose calendar', style: AppTheme.title3),
                const SizedBox(height: 4),
                Text(
                  'Pick which Google Calendar receives your focus blocks.',
                  style: AppTheme.subheadline,
                ),
                const SizedBox(height: 16),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 340),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: calendars.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (_, idx) {
                      final cal = calendars[idx];
                      final selected = cal.id == _calendarId;
                      return Material(
                        color: selected
                            ? AppTheme.tertiarySystemBackground
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          onTap: () => Navigator.of(ctx).pop(cal),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 2,
                          ),
                          title: Text(
                            cal.summary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.headline.copyWith(fontSize: 15),
                          ),
                          subtitle: cal.accountName.isNotEmpty
                              ? Text(
                                  cal.accountName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTheme.caption1,
                                )
                              : null,
                          trailing: selected
                              ? Icon(
                                  Icons.check_rounded,
                                  size: 20,
                                  color: AppTheme.labelPrimary,
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (chosen != null) {
      await widget.calendarService.selectCalendar(chosen);
      await _loadState();
      if (mounted) {
        setState(() {
          _statusMessage = 'Syncing blocks to "${chosen.summary}".';
        });
      }
    }
  }

  Future<void> _handleSyncNow() async {
    if (_googleEmail == null) {
      await _handleConnectCalendar();
      return;
    }
    setState(() {
      _busy = true;
      _statusMessage = null;
    });
    try {
      final count = await widget.calendarService.syncAll(
        now: DateTime.now(),
        forceTodayReps: true,
      );
      await _loadState();
      if (mounted) {
        setState(() {
          _statusMessage = count > 0
              ? 'Synced $count event(s) to Google Calendar.'
              : 'Everything is already up to date.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Sync error: $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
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
            content: Text('Import failed: $cleanError'),
            backgroundColor: AppTheme.systemRed,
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
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        slivers: [
          SliverAppBar.large(
            backgroundColor: AppTheme.systemBackground,
            surfaceTintColor: Colors.transparent,
            scrolledUnderElevation: 0,
            elevation: 0,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_rounded,
                color: AppTheme.labelPrimary,
              ),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Text(
              'Settings',
              style: AppTheme.largeTitle.copyWith(
                fontSize: 30,
                letterSpacing: -0.6,
              ),
            ),
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                if (_statusMessage != null) ...[
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
                    decoration: BoxDecoration(
                      color: AppTheme.tertiarySystemBackground,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 18,
                          color: AppTheme.labelPrimary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _statusMessage!,
                            style: AppTheme.footnote.copyWith(
                              color: AppTheme.labelPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppTheme.labelSecondary,
                          ),
                          onPressed: () =>
                              setState(() => _statusMessage = null),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 1. Account & Cross-Device Sync (Android <-> Web <-> iOS PWA)
                _M3SettingsGroup(
                  title: 'Account & Sync',
                  footer:
                      'Sign in to sync your chats, bottlenecks, and stats with zen-focus-app.netlify.app on desktop & iOS.',
                  children: [
                    _M3SettingsTile(
                      key: const Key('settings_account_button'),
                      icon: isSignedIn
                          ? Icons.verified_user_outlined
                          : Icons.person_outline_rounded,
                      title: isSignedIn ? 'Zen Account' : 'Sign in to Zen',
                      subtitle: isSignedIn
                          ? _accountSession!.email
                          : 'Sync across Android, iOS & Web',
                      onTap: _busy
                          ? null
                          : (isSignedIn
                              ? _handleAccountSignOut
                              : _handleAccountSignIn),
                      trailing: _M3StatusPill(
                        label: isSignedIn ? 'Sign out' : 'Sign in',
                        textColor: isSignedIn
                            ? AppTheme.systemRed
                            : AppTheme.labelPrimary,
                        backgroundColor: isSignedIn
                            ? AppTheme.systemRed.withValues(alpha: 0.12)
                            : AppTheme.tertiarySystemBackground,
                      ),
                    ),
                    if (isSignedIn)
                      _M3SettingsTile(
                        key: const Key('settings_account_sync_now'),
                        icon: Icons.cloud_sync_rounded,
                        title: 'Sync now',
                        subtitle: _lastAccountSyncIso != null
                            ? 'Active two-way sync enabled'
                            : 'Tap to sync with Web & iOS',
                        onTap: _busy ? null : () => _handleAccountSyncNow(),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppTheme.labelTertiary,
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 22),

                // 2. Google Calendar (Native Android CalendarContract sync)
                _M3SettingsGroup(
                  title: 'Google Calendar',
                  footer:
                      'Focus blocks sync directly into your Google Calendar in each chat\'s color.',
                  children: [
                    _M3SettingsTile(
                      key: const Key('connect_calendar_button'),
                      icon: isCalendarConnected
                          ? Icons.account_circle_rounded
                          : Icons.calendar_today_rounded,
                      title: isCalendarConnected
                          ? 'Google Calendar'
                          : 'Connect Google Calendar',
                      subtitle: _googleEmail ?? 'Tap to allow calendar access',
                      onTap: _busy
                          ? null
                          : (isCalendarConnected
                              ? _handleDisconnectCalendar
                              : _handleConnectCalendar),
                      trailing: _M3StatusPill(
                        label: isCalendarConnected ? 'Disconnect' : 'Connect',
                        textColor: isCalendarConnected
                            ? AppTheme.systemRed
                            : AppTheme.labelPrimary,
                        backgroundColor: isCalendarConnected
                            ? AppTheme.systemRed.withValues(alpha: 0.12)
                            : AppTheme.tertiarySystemBackground,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('choose_calendar_button'),
                      icon: Icons.calendar_month_rounded,
                      title: 'Synced calendar',
                      subtitle: _calendarName ??
                          (isCalendarConnected
                              ? 'Primary Google Calendar'
                              : 'Not selected'),
                      onTap: _busy ? null : _handlePickCalendar,
                      trailing: _M3StatusPill(
                        label: '$_pendingSyncCount queued',
                        textColor: _pendingSyncCount > 0
                            ? AppTheme.systemOrange
                            : AppTheme.labelSecondary,
                        backgroundColor: AppTheme.tertiarySystemBackground,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('sync_now_button'),
                      icon: Icons.sync_rounded,
                      title: 'Sync calendar now',
                      subtitle: 'Push pending blocks to Google Calendar',
                      onTap: _busy ? null : _handleSyncNow,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // 3. Chats (Manage, rename, recolor, bio, goal, or add)
                _M3SettingsGroup(
                  title: 'Chats',
                  footer:
                      'Tap any chat to edit its name, bio, color, daily goal, or delete it.',
                  children: [
                    ..._topHabits.map((habit) {
                      final colorSpec =
                          GoogleCalendarColors.byId(habit.calendarColorId);
                      return _M3SettingsTile(
                        leadingWidget: Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: colorSpec.color.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Container(
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: colorSpec.color,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                        title: habit.name,
                        subtitle: '${habit.goal} min/day · ${colorSpec.name}',
                        onTap: () => _handleEditChat(habit),
                        trailing: Icon(
                          Icons.chevron_right_rounded,
                          size: 20,
                          color: AppTheme.labelTertiary,
                        ),
                      );
                    }),
                    _M3SettingsTile(
                      key: const Key('settings_add_chat_button'),
                      icon: Icons.add_rounded,
                      title: 'Add new chat',
                      subtitle: 'Create a custom focus chat',
                      onTap: _handleAddChat,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // 4. Backup & Restore
                _M3SettingsGroup(
                  title: 'Backup & restore',
                  footer:
                      'Export a full local JSON snapshot or restore your chats, sessions, and bottlenecks cleanly.',
                  children: [
                    _M3SettingsTile(
                      key: const Key('export_json_button'),
                      icon: Icons.upload_file_rounded,
                      title: 'Export all data as JSON',
                      subtitle: 'Save, copy, or share a complete backup',
                      onTap: _busy ? null : _handleExportJson,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('import_json_button'),
                      icon: Icons.download_rounded,
                      title: 'Import from JSON',
                      subtitle: 'Restore chats, sessions, and bottlenecks',
                      onTap: _busy ? null : _handleImportJson,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 22),

                // 5. About
                _M3SettingsGroup(
                  title: 'About',
                  children: [
                    _M3SettingsTile(
                      key: const Key('settings_daily_target_tile'),
                      icon: Icons.track_changes_rounded,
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
                      icon: Icons.info_outline_rounded,
                      title: 'App version',
                      subtitle: '${AppBrand.appName} $_installedVersion',
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_check_updates_button'),
                      icon: Icons.system_update_rounded,
                      title: 'Check for updates',
                      subtitle: 'Automatically checks for new releases',
                      onTap: _busy ? null : _handleCheckForUpdates,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                    _M3SettingsTile(
                      key: const Key('settings_send_feedback_button'),
                      icon: Icons.chat_bubble_outline_rounded,
                      title: 'Send feedback',
                      subtitle: 'Send straight to the Zen team',
                      onTap: _busy ? null : _handleSendFeedback,
                      trailing: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: AppTheme.labelTertiary,
                      ),
                    ),
                  ],
                ),
              ]),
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

  BorderRadius _radiusForIndex(int index, int total) {
    const outer = Radius.circular(24);
    const inner = Radius.circular(4);
    if (total == 1) {
      return const BorderRadius.all(outer);
    }
    if (index == 0) {
      return const BorderRadius.vertical(top: outer, bottom: inner);
    }
    if (index == total - 1) {
      return const BorderRadius.vertical(top: inner, bottom: outer);
    }
    return const BorderRadius.all(inner);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 10),
          child: Text(
            title,
            style: AppTheme.footnote.copyWith(
              fontFamily: AppTheme.headingFont,
              fontWeight: FontWeight.w500,
              fontSize: 13.5,
              color: AppTheme.labelSecondary,
            ),
          ),
        ),
        for (int i = 0; i < children.length; i++) ...[
          if (i > 0) const SizedBox(height: 2.5),
          ClipRRect(
            borderRadius: _radiusForIndex(i, children.length),
            child: Material(
              color: AppTheme.secondarySystemBackground,
              child: children[i],
            ),
          ),
        ],
        if (footer != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
            child: Text(
              footer!,
              style: AppTheme.caption1.copyWith(
                fontSize: 12.5,
                height: 1.4,
                color: AppTheme.labelTertiary,
              ),
            ),
          ),
      ],
    );
  }
}

class _M3SettingsTile extends StatelessWidget {
  final IconData? icon;
  final Widget? leadingWidget;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  const _M3SettingsTile({
    super.key,
    this.icon,
    this.leadingWidget,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final content = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          leadingWidget ??
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppTheme.tertiarySystemBackground,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: Icon(
                  icon,
                  size: 20,
                  color: AppTheme.labelPrimary,
                ),
              ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.headline.copyWith(
                    fontSize: 15.5,
                    height: 1.25,
                  ),
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.footnote.copyWith(
                      fontSize: 13,
                      color: AppTheme.labelSecondary,
                      height: 1.3,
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
    return InkWell(
      onTap: onTap,
      child: content,
    );
  }
}

class _M3StatusPill extends StatelessWidget {
  final String label;
  final Color textColor;
  final Color backgroundColor;

  const _M3StatusPill({
    required this.label,
    required this.textColor,
    required this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(100),
      ),
      child: Text(
        label,
        style: AppTheme.caption1.copyWith(
          fontFamily: AppTheme.headingFont,
          fontWeight: FontWeight.w500,
          fontSize: 12.5,
          color: textColor,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}
