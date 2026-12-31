import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AppUpdateInfo {
  final String version;
  final String releaseNotes;
  final String downloadUrl;
  final String source; // 'github' or 'netlify'

  const AppUpdateInfo({
    required this.version,
    required this.releaseNotes,
    required this.downloadUrl,
    required this.source,
  });
}

enum ApkInstallStatus {
  started,
  needsPermission,
  failed,
}

class AppUpdateService {
  static const String currentVersionFallback = '4.1.4';
  static const String githubLatestReleaseUrl =
      'https://api.github.com/repos/etreks/Zen-habit-/releases/latest';
  static const String netlifyReleaseFallbackUrl =
      'https://zen-focus-app.netlify.app/api/release';

  static const MethodChannel _channel = MethodChannel(
    'com.zen.generalized/app_updater',
  );

  final http.Client _client;

  AppUpdateService({http.Client? client}) : _client = client ?? http.Client();

  /// Returns the currently installed app versionName (e.g. "1.1.0").
  static Future<String> getInstalledVersion() async {
    try {
      final info = await _channel.invokeMapMethod<String, dynamic>(
        'getAppVersion',
      );
      final name = info?['versionName']?.toString().trim();
      if (name != null && name.isNotEmpty) return name;
    } catch (_) {}
    return currentVersionFallback;
  }

  static Future<String?> getInstalledPackageName() async {
    try {
      final info = await _channel.invokeMapMethod<String, dynamic>(
        'getAppVersion',
      );
      final pkg = info?['packageName']?.toString().trim();
      if (pkg != null && pkg.isNotEmpty) return pkg;
    } catch (_) {}
    return null;
  }

  /// Compares two semantic version strings (e.g. "1.2.0" vs "1.1.0").
  /// Returns > 0 if [a] is newer than [b], 0 if equal, < 0 if older.
  static int compareVersions(String a, String b) {
    ({List<int> core, bool isPreRelease}) parse(String v) {
      final noBuild =
          v.trim().replaceFirst(RegExp(r'^[vV]'), '').split('+').first;
      final dashIdx = noBuild.indexOf('-');
      final coreStr = dashIdx >= 0 ? noBuild.substring(0, dashIdx) : noBuild;
      final core = coreStr
          .split('.')
          .map(
            (part) =>
                int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0,
          )
          .toList();
      return (core: core, isPreRelease: dashIdx >= 0);
    }

    final pa = parse(a);
    final pb = parse(b);
    final maxLen =
        pa.core.length > pb.core.length ? pa.core.length : pb.core.length;
    for (var i = 0; i < maxLen; i++) {
      final va = i < pa.core.length ? pa.core[i] : 0;
      final vb = i < pb.core.length ? pb.core[i] : 0;
      if (va != vb) return va.compareTo(vb);
    }
    if (pa.isPreRelease != pb.isPreRelease) {
      return pa.isPreRelease ? -1 : 1;
    }
    return 0;
  }

  /// Checks GitHub Releases first, falling back to Netlify release manifest.
  /// Returns an [AppUpdateInfo] only if a newer version with an APK URL exists.
  Future<AppUpdateInfo?> checkForUpdate({String? installedVersionOverride}) async {
    final installed = installedVersionOverride ?? await getInstalledVersion();

    final fromGithub = await _checkGithubRelease();
    if (fromGithub != null &&
        compareVersions(fromGithub.version, installed) > 0) {
      return fromGithub;
    }

    final fromNetlify = await _checkNetlifyRelease();
    if (fromNetlify != null &&
        compareVersions(fromNetlify.version, installed) > 0) {
      return fromNetlify;
    }

    return null;
  }

  Future<AppUpdateInfo?> _checkGithubRelease() async {
    try {
      final res = await _client
          .get(
            Uri.parse(githubLatestReleaseUrl),
            headers: const {
              'Accept': 'application/vnd.github+json',
              'User-Agent': 'Zen-Android-App',
            },
          )
          .timeout(const Duration(seconds: 7));
      if (res.statusCode != 200) return null;
      final map = jsonDecode(res.body);
      if (map is! Map<String, dynamic>) return null;

      final tag = (map['tag_name'] as String? ?? '').trim();
      final notes = (map['body'] as String? ?? '').trim();
      final assets = map['assets'] as List<dynamic>? ?? const [];
      final pkgName = await getInstalledPackageName();
      String? apkUrl;
      for (final asset in assets) {
        if (asset is Map<String, dynamic>) {
          final name = (asset['name'] as String? ?? '').toLowerCase();
          final url = asset['browser_download_url'] as String?;
          if (!name.endsWith('.apk') || url == null || url.isEmpty) continue;
          if (AppBrand.isNow || pkgName == 'com.zen.now') {
            if (name == 'now.apk' || name.contains('now')) {
              apkUrl = url;
              break;
            }
          } else if (pkgName == 'com.satyampanwar.habitchats') {
            if (name == 'zen-personal.apk' || name.contains('personal')) {
              apkUrl = url;
              break;
            }
          } else {
            if (name == 'zen.apk' ||
                name == 'zen.generalized.apk' ||
                name == 'zen(generalized).apk' ||
                (name.contains('zen') &&
                    !name.contains('personal') &&
                    !name.contains('now'))) {
              apkUrl = url;
              break;
            }
          }
        }
      }
      if (tag.isEmpty || apkUrl == null) return null;
      return AppUpdateInfo(
        version: tag.replaceFirst(RegExp(r'^[vV]'), ''),
        releaseNotes: notes.isEmpty
            ? 'New improvements and fixes are ready.'
            : notes,
        downloadUrl: apkUrl,
        source: 'github',
      );
    } catch (_) {
      return null;
    }
  }

  Future<AppUpdateInfo?> _checkNetlifyRelease() async {
    try {
      final pkgName = await getInstalledPackageName();
      final channel = (AppBrand.isNow || pkgName == 'com.zen.now')
          ? 'now'
          : (pkgName == 'com.satyampanwar.habitchats'
              ? 'personal'
              : 'generalized');
      final uri = Uri.parse('$netlifyReleaseFallbackUrl?channel=$channel');
      final res = await _client.get(uri).timeout(const Duration(seconds: 7));
      if (res.statusCode != 200) return null;
      final map = jsonDecode(res.body);
      if (map is! Map<String, dynamic>) return null;

      final version = (map['version'] as String? ?? '').trim();
      final url = (map['downloadUrl'] as String? ?? '').trim();
      final notes = (map['notes'] as String? ?? '').trim();
      if (version.isEmpty || url.isEmpty) return null;
      return AppUpdateInfo(
        version: version.replaceFirst(RegExp(r'^[vV]'), ''),
        releaseNotes: notes.isEmpty
            ? 'New improvements and fixes are ready.'
            : notes,
        downloadUrl: url,
        source: 'netlify',
      );
    } catch (_) {
      return null;
    }
  }

  /// Downloads the APK to app cache with progress reporting and invokes Android's
  /// native package installer.
  Future<ApkInstallStatus> downloadAndInstall(
    AppUpdateInfo info, {
    void Function(double progress)? onProgress,
  }) async {
    File? apkFile;
    IOSink? sink;
    bool completedDownload = false;
    try {
      final tempDir = await getTemporaryDirectory();
      final safeVer = info.version.replaceAll(RegExp(r'[^0-9A-Za-z._-]'), '_');
      apkFile = File(p.join(tempDir.path, 'zen_update_$safeVer.apk'));

      // Clean up older cached update APKs to avoid wasting storage.
      try {
        for (final entry in tempDir.listSync()) {
          if (entry is File &&
              p.basename(entry.path).startsWith('zen_update_') &&
              entry.path != apkFile.path) {
            entry.deleteSync();
          }
        }
      } catch (_) {}

      final request = http.Request('GET', Uri.parse(info.downloadUrl));
      final response =
          await _client.send(request).timeout(const Duration(seconds: 25));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return ApkInstallStatus.failed;
      }

      sink = apkFile.openWrite();

      final totalBytes = response.contentLength ?? 0;
      int received = 0;

      await for (final chunk
          in response.stream.timeout(const Duration(seconds: 30))) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0 && onProgress != null) {
          onProgress((received / totalBytes).clamp(0.0, 1.0));
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      completedDownload = true;

      onProgress?.call(1.0);
      final status = await _channel.invokeMethod<String>(
        'installApk',
        {'filePath': apkFile.path},
      );
      if (status == 'needs_permission') {
        return ApkInstallStatus.needsPermission;
      }
      if (status == 'started') {
        return ApkInstallStatus.started;
      }
      return ApkInstallStatus.failed;
    } catch (_) {
      return ApkInstallStatus.failed;
    } finally {
      try {
        await sink?.close();
      } catch (_) {}
      if (!completedDownload && apkFile != null && apkFile.existsSync()) {
        try {
          apkFile.deleteSync();
        } catch (_) {}
      }
    }
  }
}
