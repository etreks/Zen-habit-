import 'dart:io';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/database/database_manager.dart';
import 'package:habit_chats/data/services/export_import_service.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';

class RecoveryScreen extends StatefulWidget {
  final DatabaseInitResult initResult;
  final Future<void> Function() onRetry;

  const RecoveryScreen({
    super.key,
    required this.initResult,
    required this.onRetry,
  });

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  bool _isRetrying = false;
  String? _exportedJsonPreview;
  String? _statusNote;

  Future<void> _handleExportData() async {
    try {
      final sourcePath =
          widget.initResult.backupFilePath ?? widget.initResult.dbFilePath;
      final jsonStr = ExportImportService.exportRawSqliteFileToJson(sourcePath);

      final dir = File(sourcePath).parent;
      final outPath = p.join(
        dir.path,
        'habit_chats_recovery_export_v${widget.initResult.existingDbVersion ?? 1}.json',
      );
      await File(outPath).writeAsString(jsonStr);

      if (mounted) {
        setState(() {
          _exportedJsonPreview = jsonStr;
          _statusNote = 'Exported backup JSON to $outPath';
        });
      }

      try {
        await Share.shareXFiles([XFile(outPath)], text: 'Habit Chats Data Export');
      } catch (_) {}
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusNote = 'Export failed: $e';
        });
      }
    }
  }

  Future<void> _handleRetry() async {
    setState(() {
      _isRetrying = true;
      _statusNote = null;
    });
    try {
      await widget.onRetry();
    } finally {
      if (mounted) {
        setState(() {
          _isRetrying = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final isDowngrade =
        widget.initResult.status == DatabaseStatus.downgradeDetected;
    final backupPath = widget.initResult.backupFilePath;

    return Scaffold(
      backgroundColor: AppTheme.systemBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.systemBackground,
        title: Text(
          isDowngrade ? 'Newer Database Detected' : 'Database Recovery',
          style: AppTheme.headline,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 20),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppTheme.secondarySystemBackground,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isDowngrade
                          ? CupertinoIcons.arrow_down_circle_fill
                          : CupertinoIcons.shield_lefthalf_fill,
                      color: AppTheme.systemBlue,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    isDowngrade
                        ? 'Please install the newer version'
                        : 'Your data is safe and backed up',
                    textAlign: TextAlign.center,
                    style: AppTheme.title2,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    isDowngrade
                        ? (widget.initResult.errorMessage ??
                            'The database on this device uses schema version '
                                'v${widget.initResult.existingDbVersion}, which is newer '
                                'than this app build (v${widget.initResult.targetSchemaVersion}). '
                                'Your database has not been modified.')
                        : 'The database upgrade from v${widget.initResult.existingDbVersion} '
                            'to v${widget.initResult.targetSchemaVersion} did not complete. '
                            'Your database was backed up before the upgrade ran and restored intact.',
                    textAlign: TextAlign.center,
                    style: AppTheme.subheadline,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            if (backupPath != null)
              CupertinoInsetGroupedSection(
                header: 'Backup file',
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Text(
                      backupPath,
                      style: AppTheme.caption1.copyWith(
                        color: AppTheme.labelSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 20),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: CupertinoButton(
                      key: const Key('recovery_export_button'),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      color: AppTheme.secondarySystemBackground,
                      borderRadius: BorderRadius.circular(12),
                      onPressed: _handleExportData,
                      child: Text(
                        'Export data',
                        style: AppTheme.headline.copyWith(
                          color: AppTheme.systemBlue,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: CupertinoButton(
                      key: const Key('recovery_retry_button'),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      color: AppTheme.systemBlue,
                      borderRadius: BorderRadius.circular(12),
                      onPressed: _isRetrying ? null : _handleRetry,
                      child: Text(
                        _isRetrying ? 'Retrying…' : 'Retry',
                        style: AppTheme.headline.copyWith(
                          color: AppTheme.systemBackground,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (_statusNote != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Text(
                  _statusNote!,
                  style: AppTheme.footnote.copyWith(color: AppTheme.systemBlue),
                ),
              ),
            if (_exportedJsonPreview != null) ...[
              const SizedBox(height: 20),
              CupertinoInsetGroupedSection(
                header: 'Exported JSON Backup',
                children: [
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: CupertinoButton(
                            padding: EdgeInsets.zero,
                            minSize: 28,
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: _exportedJsonPreview!),
                              );
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Copied JSON backup'),
                                ),
                              );
                            },
                            child: const Text('Copy JSON'),
                          ),
                        ),
                        SizedBox(
                          height: 200,
                          child: SingleChildScrollView(
                            child: SelectableText(
                              _exportedJsonPreview!,
                              style: AppTheme.caption2.copyWith(
                                color: AppTheme.labelPrimary,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
