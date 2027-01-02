import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class VoiceRecordingResult {
  final String path;
  final int durationSec;

  const VoiceRecordingResult({
    required this.path,
    required this.durationSec,
  });
}

class VoicePlaybackState {
  final bool isPlaying;
  final String? path;
  final int positionMs;
  final int durationMs;

  const VoicePlaybackState({
    this.isPlaying = false,
    this.path,
    this.positionMs = 0,
    this.durationMs = 0,
  });

  static const idle = VoicePlaybackState();

  double get progress {
    if (durationMs <= 0) return 0;
    return (positionMs / durationMs).clamp(0.0, 1.0);
  }
}

/// Native Android voice note recording & playback bridge with transparent
/// download & local caching for cloud-synced remote audio URLs.
class VoiceNoteService {
  static final VoiceNoteService instance = VoiceNoteService._();

  static const MethodChannel _channel =
      MethodChannel('com.zen.generalized/voice_notes');

  final ValueNotifier<VoicePlaybackState> playback =
      ValueNotifier<VoicePlaybackState>(VoicePlaybackState.idle);

  /// Non-null while downloading a collaborator's cloud voice note to cache.
  final ValueNotifier<String?> loadingPath = ValueNotifier<String?>(null);

  Timer? _pollTimer;
  bool _handlerBound = false;
  String? _activeLogicalPath;

  VoiceNoteService._();

  static bool get _isSupported => !kIsWeb && Platform.isAndroid;

  static String formatDuration(int seconds) {
    final safe = seconds.clamp(0, 35999);
    final mins = safe ~/ 60;
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  static bool isRemoteUrl(String path) =>
      path.startsWith('http://') || path.startsWith('https://');

  static String _cacheKeyForUrl(String url) {
    var h = 2166136261;
    for (final unit in url.codeUnits) {
      h ^= unit;
      h = (h * 16777619) & 0x7fffffff;
    }
    final tail = Uri.tryParse(url)?.pathSegments.lastOrNull ?? 'clip';
    final safeTail = tail.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
    return 'remote_${safeTail}_$h.m4a';
  }

  Future<String?> _resolvePlayableLocalPath(String rawPath) async {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) return null;
    if (!isRemoteUrl(trimmed)) {
      return File(trimmed).existsSync() ? trimmed : null;
    }
    try {
      final docs = await getApplicationDocumentsDirectory();
      final cacheDir = Directory(p.join(docs.path, 'voice_notes_cache'));
      if (!cacheDir.existsSync()) {
        await cacheDir.create(recursive: true);
      }
      final cachedFile = File(p.join(cacheDir.path, _cacheKeyForUrl(trimmed)));
      if (cachedFile.existsSync() && cachedFile.lengthSync() > 0) {
        return cachedFile.path;
      }
      final res = await http
          .get(Uri.parse(trimmed))
          .timeout(const Duration(seconds: 20));
      if (res.statusCode >= 200 &&
          res.statusCode < 300 &&
          res.bodyBytes.isNotEmpty) {
        await cachedFile.writeAsBytes(res.bodyBytes, flush: true);
        return cachedFile.path;
      }
    } catch (_) {}
    return null;
  }

  void _ensureHandler() {
    if (_handlerBound) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'playbackCompleted') {
        _stopPolling();
        _activeLogicalPath = null;
        playback.value = VoicePlaybackState.idle;
      }
    });
  }

  Future<bool> ensurePermission() async {
    if (!_isSupported) return false;
    _ensureHandler();
    try {
      final has = await _channel.invokeMethod<bool>('hasPermission') ?? false;
      if (has) return true;
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> startRecording() async {
    if (!_isSupported) return false;
    _ensureHandler();
    try {
      final granted = await ensurePermission();
      if (!granted) return false;
      _stopPolling();
      _activeLogicalPath = null;
      playback.value = VoicePlaybackState.idle;
      final path = await _channel.invokeMethod<String>('startRecording');
      return path != null && path.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<VoiceRecordingResult?> stopRecording() async {
    if (!_isSupported) return null;
    try {
      final raw = await _channel
          .invokeMethod<Map<dynamic, dynamic>>('stopRecording');
      if (raw == null) return null;
      final path = raw['path'] as String?;
      final dur = (raw['durationSec'] as num?)?.toInt() ?? 1;
      if (path == null || path.isEmpty) return null;
      return VoiceRecordingResult(path: path, durationSec: dur);
    } catch (_) {
      return null;
    }
  }

  Future<void> cancelRecording() async {
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancelRecording');
    } catch (_) {}
  }

  /// Returns `true` when playback started/paused cleanly, `false` if audio
  /// could not be fetched or found on disk.
  Future<bool> togglePlay(String path) async {
    if (!_isSupported || path.trim().isEmpty) return false;
    _ensureHandler();
    final cur = playback.value;
    try {
      if (cur.path == path && cur.isPlaying) {
        final raw =
            await _channel.invokeMethod<Map<dynamic, dynamic>>('pause');
        _stopPolling();
        _applyState(raw);
        return true;
      }

      if (isRemoteUrl(path)) {
        loadingPath.value = path;
      }
      final localPath = await _resolvePlayableLocalPath(path);
      if (loadingPath.value == path) {
        loadingPath.value = null;
      }
      if (localPath == null) {
        _stopPolling();
        _activeLogicalPath = null;
        playback.value = VoicePlaybackState.idle;
        return false;
      }

      _activeLogicalPath = path;
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'play',
        {'path': localPath},
      );
      _applyState(raw);
      _startPolling();
      return true;
    } catch (_) {
      if (loadingPath.value == path) loadingPath.value = null;
      _stopPolling();
      _activeLogicalPath = null;
      playback.value = VoicePlaybackState.idle;
      return false;
    }
  }

  Future<void> seekToFraction(String path, double fraction) async {
    if (!_isSupported) return;
    final cur = playback.value;
    if (cur.path != path || cur.durationMs <= 0) return;
    final targetMs = (cur.durationMs * fraction.clamp(0.0, 1.0)).round();
    try {
      final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
        'seekTo',
        {'positionMs': targetMs},
      );
      _applyState(raw);
    } catch (_) {}
  }

  Future<void> stopPlayback() async {
    _stopPolling();
    _activeLogicalPath = null;
    playback.value = VoicePlaybackState.idle;
    if (!_isSupported) return;
    try {
      await _channel.invokeMethod<void>('stopPlayback');
    } catch (_) {}
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(milliseconds: 180), (_) async {
      try {
        final raw = await _channel
            .invokeMethod<Map<dynamic, dynamic>>('getPlaybackState');
        _applyState(raw);
        if (!playback.value.isPlaying) {
          _stopPolling();
        }
      } catch (_) {
        _stopPolling();
      }
    });
  }

  void _stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
  }

  void _applyState(Map<dynamic, dynamic>? raw) {
    if (raw == null) {
      playback.value = VoicePlaybackState.idle;
      return;
    }
    final rawPath = raw['path'] as String?;
    playback.value = VoicePlaybackState(
      isPlaying: raw['isPlaying'] == true,
      path: rawPath == null ? null : (_activeLogicalPath ?? rawPath),
      positionMs: (raw['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
    );
  }
}
