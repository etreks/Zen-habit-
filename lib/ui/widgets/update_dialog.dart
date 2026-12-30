import 'package:flutter/material.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/data/services/app_update_service.dart';

/// Minimal Swiss bottom sheet that downloads and triggers Android's native
/// 1-tap APK installer while showing live download progress.
Future<void> showAppUpdateSheet({
  required BuildContext context,
  required AppUpdateInfo info,
  required AppUpdateService updateService,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isDismissible: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => _AppUpdateSheetBody(
      info: info,
      updateService: updateService,
    ),
  );
}

class _AppUpdateSheetBody extends StatefulWidget {
  final AppUpdateInfo info;
  final AppUpdateService updateService;

  const _AppUpdateSheetBody({
    required this.info,
    required this.updateService,
  });

  @override
  State<_AppUpdateSheetBody> createState() => _AppUpdateSheetBodyState();
}

class _AppUpdateSheetBodyState extends State<_AppUpdateSheetBody> {
  bool _downloading = false;
  double _progress = 0;
  String? _statusMessage;

  Future<void> _startDownload() async {
    setState(() {
      _downloading = true;
      _progress = 0;
      _statusMessage = null;
    });
    final status = await widget.updateService.downloadAndInstall(
      widget.info,
      onProgress: (p) {
        if (mounted) setState(() => _progress = p);
      },
    );
    if (!mounted) return;
    if (status == ApkInstallStatus.started) {
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _downloading = false;
      if (status == ApkInstallStatus.needsPermission) {
        _statusMessage =
            'Allow "Install unknown apps" for ${AppBrand.appName}, then tap Update again.';
      } else {
        _statusMessage = 'Download failed. Check your connection and retry.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final pct = (_progress * 100).round();
    return PopScope(
      canPop: !_downloading,
      child: Container(
      decoration: BoxDecoration(
        color: AppTheme.systemBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(22, 12, 22, 26),
      child: SafeArea(
        top: false,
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
            Text(
              '${AppBrand.appName} ${widget.info.version} is ready',
              style: AppTheme.title2,
            ),
            const SizedBox(height: 8),
            Text(
              widget.info.releaseNotes,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.subheadline.copyWith(height: 1.45),
            ),
            const SizedBox(height: 18),
            if (_downloading) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(100),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 5,
                  backgroundColor: AppTheme.tertiarySystemBackground,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    AppTheme.labelPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                _progress > 0 ? 'Downloading · $pct%' : 'Starting download…',
                style: AppTheme.caption1.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ] else ...[
              if (_statusMessage != null) ...[
                Text(
                  _statusMessage!,
                  style: AppTheme.caption1.copyWith(color: AppTheme.systemOrange),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(
                        'Later',
                        style: AppTheme.footnote.copyWith(
                          color: AppTheme.labelSecondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: FilledButton(
                      key: const Key('update_sheet_install_button'),
                      onPressed: _startDownload,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.labelPrimary,
                        foregroundColor: AppTheme.systemBackground,
                        shape: const StadiumBorder(),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                      ),
                      child: Text(
                        'Update now',
                        style: AppTheme.headline.copyWith(
                          fontSize: 14.5,
                          color: AppTheme.systemBackground,
                        ),
                      ),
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
  }
}
