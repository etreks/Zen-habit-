import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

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

/// Native Android voice note recording & playback bridge.
/// Safe no-op in unit tests and non-Android targets.
class VoiceNoteService {
  static final VoiceNoteService instance = VoiceNoteService._();

  static const MethodChannel _channel =
      MethodChannel('com.zen.generalized/voice_notes');

  final ValueNotifier<VoicePlaybackState> playback =
      ValueNotifier<VoicePlaybackState>(VoicePlaybackState.idle);

  Timer? _pollTimer;
  bool _handlerBound = false;

  VoiceNoteService._();

  static bool get _isSupported => !kIsWeb && Platform.isAndroid;

  static String formatDuration(int seconds) {
    final safe = seconds.clamp(0, 35999);
    final mins = safe ~/ 60;
    final secs = (safe % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  void _ensureHandler() {
    if (_handlerBound) return;
    _handlerBound = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'playbackCompleted') {
        _stopPolling();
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

  Future<void> togglePlay(String path) async {
    if (!_isSupported || path.trim().isEmpty) return;
    _ensureHandler();
    final cur = playback.value;
    try {
      if (cur.path == path && cur.isPlaying) {
        final raw =
            await _channel.invokeMethod<Map<dynamic, dynamic>>('pause');
        _stopPolling();
        _applyState(raw);
      } else {
        final raw = await _channel.invokeMethod<Map<dynamic, dynamic>>(
          'play',
          {'path': path},
        );
        _applyState(raw);
        _startPolling();
      }
    } catch (_) {
      _stopPolling();
      playback.value = VoicePlaybackState.idle;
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
    playback.value = VoicePlaybackState(
      isPlaying: raw['isPlaying'] == true,
      path: raw['path'] as String?,
      positionMs: (raw['positionMs'] as num?)?.toInt() ?? 0,
      durationMs: (raw['durationMs'] as num?)?.toInt() ?? 0,
    );
  }
}
