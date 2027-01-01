import 'dart:async';
import 'dart:convert';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_brand.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/date_utils.dart';
import 'package:habit_chats/data/models/bottleneck.dart';
import 'package:habit_chats/data/services/bottleneck_media_service.dart';
import 'package:habit_chats/data/services/voice_note_service.dart';
import 'package:habit_chats/ui/widgets/zen_auto_list_formatter.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';
import 'package:habit_chats/ui/widgets/zen_voice_note_player.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

class BottleneckPageResult {
  final String title;
  final String solutionNotes;
  final List<String> photoPaths;
  final List<BottleneckMilestone> milestones;
  final bool archived;
  final bool? setOvercome;
  final bool navigateToHome;
  final bool switchToTracker;
  final bool focusNow;
  final bool discardChanges;
  final bool alreadySaved;

  const BottleneckPageResult({
    this.title = '',
    this.solutionNotes = '',
    this.photoPaths = const [],
    this.milestones = const [],
    this.archived = false,
    this.setOvercome,
    this.navigateToHome = false,
    this.switchToTracker = false,
    this.focusNow = false,
    this.discardChanges = false,
    this.alreadySaved = false,
  });
}

class _CheckpointDraft {
  final String id;
  final TextEditingController controller;
  final FocusNode focusNode;
  bool isChecked;

  _CheckpointDraft({
    required this.id,
    required String text,
    required this.isChecked,
  })  : controller = TextEditingController(text: text),
        focusNode = FocusNode();

  void dispose() {
    controller.dispose();
    focusNode.dispose();
  }
}

class _NoteBlock {
  final String id;
  final bool isVoice;
  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? audioPath;
  final int audioDurationSec;

  _NoteBlock.text({
    required this.id,
    required String initialText,
  })  : isVoice = false,
        controller = TextEditingController(text: initialText),
        focusNode = FocusNode(),
        audioPath = null,
        audioDurationSec = 0;

  _NoteBlock.voice({
    required this.id,
    required String path,
    required int durationSec,
  })  : isVoice = true,
        controller = null,
        focusNode = null,
        audioPath = path,
        audioDurationSec = durationSec;

  void dispose() {
    controller?.dispose();
    focusNode?.dispose();
  }
}

class _MilestoneDraft {
  final String note;
  final String? audioPath;
  final int? audioDurationSec;

  const _MilestoneDraft({
    required this.note,
    this.audioPath,
    this.audioDurationSec,
  });
}

/// Full-page brutalistic, box-free Bottleneck page.
/// Strict top-to-bottom layout:
/// 1. "+ Add deadline", followed by all active (incomplete) Deadlines
/// 2. Notes section with interactive Checkpoints (+ Checklist, + Photo)
class BottleneckPageScreen extends StatefulWidget {
  final String habitName;
  final Color accentColor;
  final BottleneckItem? existing;
  final bool canArchive;
  final bool canFocus;
  final List<BottleneckCompletedEntry> completedTrackerNotes;
  final Future<void> Function(
    String title,
    String solutionNotes,
    List<String> photoPaths,
    List<BottleneckMilestone> milestones,
  )? onAutoSave;

  const BottleneckPageScreen({
    super.key,
    required this.habitName,
    required this.accentColor,
    this.existing,
    this.canArchive = true,
    this.canFocus = true,
    this.completedTrackerNotes = const [],
    this.onAutoSave,
  });

  @override
  State<BottleneckPageScreen> createState() => _BottleneckPageScreenState();
}

class _BottleneckPageScreenState extends State<BottleneckPageScreen> {
  static const _uuid = Uuid();

  late final TextEditingController _titleCtrl;
  late final List<_NoteBlock> _noteBlocks;
  late final List<_CheckpointDraft> _checkpoints;
  late final List<String> _photoPaths;
  late final List<BottleneckMilestone> _milestones;
  String? _activeTextBlockId;
  bool _recordingInNotes = false;
  Timer? _autoSaveTimer;
  bool _saveInFlight = false;
  bool _needsAnotherSave = false;
  String _lastSavedSignature = '';

  bool get _isEditing => widget.existing != null;

  _NoteBlock _createTextBlock(String initialText) {
    final block = _NoteBlock.text(id: _uuid.v4(), initialText: initialText);
    block.controller!.addListener(_scheduleAutoSave);
    block.focusNode!.addListener(() {
      if (block.focusNode!.hasFocus) {
        _activeTextBlockId = block.id;
      }
    });
    return block;
  }

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _noteBlocks = <_NoteBlock>[];
    _checkpoints = <_CheckpointDraft>[];

    // Parse solutionNotes into interleaved text blocks, inline voice notes, and checkpoints
    final buffer = <String>[];
    void flushTextBuffer() {
      if (buffer.isEmpty) return;
      final joined = buffer.join('\n').trim();
      buffer.clear();
      if (joined.isNotEmpty) {
        _noteBlocks.add(_createTextBlock(joined));
      }
    }

    final rawNotes = widget.existing?.solutionNotes ?? '';
    if (rawNotes.isNotEmpty) {
      for (final line in rawNotes.split('\n')) {
        final trimmed = line.trimLeft();
        if (trimmed.startsWith('[ ] ')) {
          final cp = _CheckpointDraft(
            id: _uuid.v4(),
            text: trimmed.substring(4),
            isChecked: false,
          );
          cp.controller.addListener(_scheduleAutoSave);
          _checkpoints.add(cp);
          continue;
        }
        if (trimmed.startsWith('[x] ') || trimmed.startsWith('[X] ')) {
          final cp = _CheckpointDraft(
            id: _uuid.v4(),
            text: trimmed.substring(4),
            isChecked: true,
          );
          cp.controller.addListener(_scheduleAutoSave);
          _checkpoints.add(cp);
          continue;
        }
        final voice = BottleneckVoiceMarker.tryParseLine(line);
        if (voice != null) {
          flushTextBuffer();
          _noteBlocks.add(
            _NoteBlock.voice(
              id: _uuid.v4(),
              path: voice.path,
              durationSec: voice.durationSec,
            ),
          );
          continue;
        }
        buffer.add(line);
      }
    }
    flushTextBuffer();

    // Ensure there is always an editable text block at the start/end so users can
    // type freely before, in-between, and after any voice message.
    if (_noteBlocks.isEmpty || _noteBlocks.last.isVoice) {
      _noteBlocks.add(_createTextBlock(''));
    }
    _activeTextBlockId =
        _noteBlocks.firstWhere((b) => !b.isVoice, orElse: () => _noteBlocks.last).id;

    _photoPaths = List<String>.from(widget.existing?.photoPaths ?? const []);
    _milestones =
        List<BottleneckMilestone>.from(widget.existing?.milestones ?? const [])
          ..sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));

    _lastSavedSignature = _currentSignature();
    _titleCtrl.addListener(_scheduleAutoSave);
  }

  @override
  void dispose() {
    _autoSaveTimer?.cancel();
    if (_recordingInNotes) {
      unawaited(VoiceNoteService.instance.cancelRecording());
    }
    _titleCtrl.removeListener(_scheduleAutoSave);
    for (final b in _noteBlocks) {
      b.controller?.removeListener(_scheduleAutoSave);
      b.dispose();
    }
    for (final cp in _checkpoints) {
      cp.controller.removeListener(_scheduleAutoSave);
      cp.dispose();
    }
    _titleCtrl.dispose();
    super.dispose();
  }

  String _currentSignature() {
    return jsonEncode({
      't': _titleCtrl.text.trim(),
      'n': _serializeNotes(),
      'p': _photoPaths,
      'm': _milestones.map((m) => m.toJson()).toList(),
    });
  }

  void _scheduleAutoSave() {
    if (widget.onAutoSave == null) return;
    _autoSaveTimer?.cancel();
    _autoSaveTimer = Timer(const Duration(milliseconds: 350), () {
      unawaited(_flushAutoSave());
    });
  }

  Future<void> _flushAutoSave() async {
    _autoSaveTimer?.cancel();
    final cb = widget.onAutoSave;
    if (cb == null) return;
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) return;

    final sig = _currentSignature();
    if (sig == _lastSavedSignature) return;

    if (_saveInFlight) {
      _needsAnotherSave = true;
      return;
    }

    _saveInFlight = true;
    try {
      final notes = _serializeNotes();
      final photos = List<String>.from(_photoPaths);
      final milestones = List<BottleneckMilestone>.from(_milestones);
      await cb(title, notes, photos, milestones);
      _lastSavedSignature = sig;
    } finally {
      _saveInFlight = false;
      if (_needsAnotherSave) {
        _needsAnotherSave = false;
        unawaited(_flushAutoSave());
      }
    }
  }

  String _serializeNotes() {
    final parts = <String>[];
    for (final b in _noteBlocks) {
      if (b.isVoice) {
        if (b.audioPath != null && b.audioPath!.isNotEmpty) {
          parts.add(BottleneckVoiceMarker.encode(b.audioDurationSec, b.audioPath!));
        }
      } else {
        final t = b.controller!.text.trim();
        if (t.isNotEmpty) parts.add(t);
      }
    }
    for (final cp in _checkpoints) {
      final text = cp.controller.text.trim();
      if (text.isEmpty) continue;
      parts.add('${cp.isChecked ? '[x]' : '[ ]'} $text');
    }
    return parts.join('\n');
  }

  Future<void> _startVoiceNoteRecording() async {
    if (_recordingInNotes) return;
    HapticFeedback.selectionClick();
    final started = await VoiceNoteService.instance.startRecording();
    if (!mounted) return;
    if (!started) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow microphone access to record voice messages.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _recordingInNotes = true);
  }

  void _insertVoiceNoteInline(VoiceRecordingResult res) {
    // Find the active text block (or last text block) and split at cursor so the
    // voice message lands directly in-between text!
    int idx = _noteBlocks.indexWhere((b) => !b.isVoice && b.id == _activeTextBlockId);
    if (idx == -1) {
      idx = _noteBlocks.lastIndexWhere((b) => !b.isVoice);
    }

    final voiceBlock = _NoteBlock.voice(
      id: _uuid.v4(),
      path: res.path,
      durationSec: res.durationSec,
    );

    _NoteBlock? trailingText;
    setState(() {
      _recordingInNotes = false;
      if (idx == -1) {
        _noteBlocks.add(voiceBlock);
        trailingText = _createTextBlock('');
        _noteBlocks.add(trailingText!);
      } else {
        final target = _noteBlocks[idx];
        final ctrl = target.controller!;
        final full = ctrl.text;
        final sel = ctrl.selection;
        final cursor = sel.isValid && sel.baseOffset >= 0 && sel.baseOffset <= full.length
            ? sel.baseOffset
            : full.length;
        final before = full.substring(0, cursor).trimRight();
        final after = full.substring(cursor).trimLeft();

        if (before.isEmpty && after.isEmpty) {
          // Insert voice right before this empty text block so typing continues underneath
          _noteBlocks.insert(idx, voiceBlock);
          trailingText = target;
        } else {
          ctrl.text = before;
          _noteBlocks.insert(idx + 1, voiceBlock);
          if (after.isNotEmpty || idx + 2 >= _noteBlocks.length || _noteBlocks[idx + 2].isVoice) {
            trailingText = _createTextBlock(after);
            _noteBlocks.insert(idx + 2, trailingText!);
          } else {
            trailingText = _noteBlocks[idx + 2];
          }
        }
      }
      _activeTextBlockId = trailingText?.id;
    });

    unawaited(_flushAutoSave());
    if (trailingText != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) trailingText!.focusNode?.requestFocus();
      });
    }
  }

  void _removeVoiceBlock(int index) {
    if (index < 0 || index >= _noteBlocks.length) return;
    final removed = _noteBlocks.removeAt(index);
    removed.dispose();

    // Merge adjacent text blocks seamlessly when removing an in-between voice message
    if (index > 0 &&
        index < _noteBlocks.length &&
        !_noteBlocks[index - 1].isVoice &&
        !_noteBlocks[index].isVoice) {
      final prev = _noteBlocks[index - 1];
      final next = _noteBlocks.removeAt(index);
      final left = prev.controller!.text.trimRight();
      final right = next.controller!.text.trimLeft();
      prev.controller!.text = left.isEmpty
          ? right
          : (right.isEmpty ? left : '$left\n$right');
      next.controller?.removeListener(_scheduleAutoSave);
      next.dispose();
    }

    if (_noteBlocks.isEmpty || _noteBlocks.last.isVoice) {
      _noteBlocks.add(_createTextBlock(''));
    }
    setState(() {});
    unawaited(_flushAutoSave());
  }

  void _addCheckpoint() {
    final draft = _CheckpointDraft(
      id: _uuid.v4(),
      text: '',
      isChecked: false,
    );
    draft.controller.addListener(_scheduleAutoSave);
    setState(() {
      _checkpoints.add(draft);
    });
    HapticFeedback.selectionClick();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) draft.focusNode.requestFocus();
    });
  }

  void _removeCheckpoint(int index) {
    if (index < 0 || index >= _checkpoints.length) return;
    final removed = _checkpoints.removeAt(index);
    removed.controller.removeListener(_scheduleAutoSave);
    setState(() {});
    removed.dispose();
    unawaited(_flushAutoSave());
  }

  Future<void> _addMilestone() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: now.add(const Duration(days: 3)),
      firstDate: now.subtract(const Duration(days: 30)),
      lastDate: now.add(const Duration(days: 365 * 3)),
      builder: (ctx, child) {
        return Theme(
          data: AppTheme.currentTheme,
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;

    final dateKey = HabitDateUtils.toLocalDateKey(picked);
    final formatted = DateFormat('MMM d').format(picked);

    final draft = await showModalBottomSheet<_MilestoneDraft>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.36),
      builder: (_) => _MilestoneNoteSheet(formattedDate: formatted),
    );

    if (draft == null || !mounted) return;
    final hasAudio = draft.audioPath != null && draft.audioPath!.isNotEmpty;
    final cleanNote = draft.note.trim();
    setState(() {
      _milestones.add(
        BottleneckMilestone(
          id: _uuid.v4(),
          dueDateKey: dateKey,
          note: cleanNote.isEmpty && !hasAudio ? 'Checkpoint' : cleanNote,
          audioPath: draft.audioPath,
          audioDurationSec: draft.audioDurationSec,
        ),
      );
      _milestones.sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    });
    unawaited(_flushAutoSave());
  }

  Future<void> _changeMilestoneDate(BottleneckMilestone target) async {
    HapticFeedback.selectionClick();
    final now = DateTime.now();
    DateTime current;
    try {
      current = HabitDateUtils.parseLocalDateKey(target.dueDateKey);
    } catch (_) {
      current = now;
    }
    final firstDate = now.subtract(const Duration(days: 365));
    final lastDate = now.add(const Duration(days: 365 * 3));
    final initial = current.isBefore(firstDate)
        ? firstDate
        : (current.isAfter(lastDate) ? lastDate : current);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
      builder: (ctx, child) {
        return Theme(
          data: AppTheme.currentTheme,
          child: child!,
        );
      },
    );
    if (picked == null || !mounted) return;
    final newDateKey = HabitDateUtils.toLocalDateKey(picked);
    if (newDateKey == target.dueDateKey) return;

    final idx = _milestones.indexWhere((m) => m.id == target.id);
    if (idx == -1) return;
    setState(() {
      _milestones[idx] = target.copyWith(
        dueDateKey: newDateKey,
        updatedAtMs: DateTime.now().millisecondsSinceEpoch,
      );
      _milestones.sort((a, b) => a.dueDateKey.compareTo(b.dueDateKey));
    });
    unawaited(_flushAutoSave());
  }

  Future<void> _pickPhoto() async {
    final paths = await BottleneckMediaService.pickAndPersistPhotos();
    if (paths.isNotEmpty && mounted) {
      setState(() => _photoPaths.addAll(paths));
      unawaited(_flushAutoSave());
    }
  }

  void _openPhotoViewer(int index) {
    final path = _photoPaths[index];
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Dismiss photo',
      barrierColor: Colors.black.withValues(alpha: 0.62),
      transitionDuration: const Duration(milliseconds: 190),
      pageBuilder: (ctx, _, __) {
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => Navigator.of(ctx).pop(),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      onTap: () {},
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.of(ctx).size.height * 0.62,
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: InteractiveViewer(
                            minScale: 0.8,
                            maxScale: 4.0,
                            child: ZenPhotoImage(
                              pathOrUrl: path,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      key: const Key('bottleneck_photo_overlay_delete'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        Navigator.of(ctx).pop();
                        if (mounted &&
                            index >= 0 &&
                            index < _photoPaths.length) {
                          setState(() => _photoPaths.removeAt(index));
                          unawaited(_flushAutoSave());
                        }
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Text(
                          'Delete',
                          style: AppTheme.body.copyWith(
                            fontSize: 13.5,
                            color: Colors.white.withValues(alpha: 0.88),
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (ctx, anim, _, child) {
        final curved = CurvedAnimation(
          parent: anim,
          curve: Curves.easeOutCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
            child: child,
          ),
        );
      },
    );
  }

  Future<void> _popWith({
    bool navigateToHome = false,
    bool switchToTracker = false,
    bool focusNow = false,
  }) async {
    await _flushAutoSave();
    if (!mounted) return;
    final title = _titleCtrl.text.trim();
    final alreadySaved =
        widget.onAutoSave != null && _currentSignature() == _lastSavedSignature;
    Navigator.of(context).pop(
      BottleneckPageResult(
        title: title,
        solutionNotes: _serializeNotes(),
        photoPaths: _photoPaths,
        milestones: _milestones,
        navigateToHome: navigateToHome,
        switchToTracker: switchToTracker,
        focusNow: focusNow,
        discardChanges: title.isEmpty,
        alreadySaved: alreadySaved,
      ),
    );
  }

  void _confirmOvercome() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(
      BottleneckPageResult(
        setOvercome: !(widget.existing?.isOvercome ?? false),
      ),
    );
  }

  void _confirmArchive() {
    HapticFeedback.selectionClick();
    Navigator.of(context).pop(const BottleneckPageResult(archived: true));
  }

  String _formatDateShort(String dateKey) {
    try {
      final d = HabitDateUtils.parseLocalDateKey(dateKey);
      return DateFormat('MMM d').format(d);
    } catch (_) {
      return dateKey;
    }
  }

  int _completedTimestamp(BottleneckMilestone m) {
    if (m.completedAtMs != null && m.completedAtMs! > 0) {
      return m.completedAtMs!;
    }
    if (m.updatedAtMs != null && m.updatedAtMs! > 0) {
      return m.updatedAtMs!;
    }
    try {
      return HabitDateUtils.parseLocalDateKey(m.dueDateKey)
          .millisecondsSinceEpoch;
    } catch (_) {
      return widget.existing?.updatedAtMs ?? 0;
    }
  }

  Widget _sectionDivider() => Divider(
        height: 1,
        thickness: 0.5,
        color: AppTheme.isDark
            ? Colors.white.withValues(alpha: 0.08)
            : Colors.black.withValues(alpha: 0.06),
      );

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final activeMilestones =
        _milestones.where((m) => !m.isCompleted).toList(growable: false);
    final completedMilestones =
        _milestones.where((m) => m.isCompleted).toList()
          ..sort(
            (a, b) =>
                _completedTimestamp(a).compareTo(_completedTimestamp(b)),
          );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _popWith();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.systemOverlayStyle,
        child: Scaffold(
          backgroundColor: AppTheme.systemBackground,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Lineless top bar: chevron-only back (returns straight to Home) | chat title | Focus | Save
              ZenGlassContainer(
                borderRadius: BorderRadius.zero,
                blurSigma: 24,
                borderColor: Colors.transparent,
                tintColor: AppTheme.glassFill,
                child: SafeArea(
                  bottom: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: 52,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Row(
                            children: [
                              IconButton(
                                key: const Key('bottleneck_back_home_button'),
                                tooltip: 'Back to Home',
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 40,
                                  minHeight: 40,
                                ),
                                icon: Icon(
                                  CupertinoIcons.chevron_back,
                                  size: 21,
                                  color: AppTheme.labelPrimary,
                                ),
                                onPressed: () => _popWith(navigateToHome: true),
                              ),
                              Expanded(
                                child: Text(
                                  widget.habitName,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppBrand.isNow
                                      ? AppTheme.editorialItalic.copyWith(
                                          fontSize: 22,
                                        )
                                      : AppTheme.title3.copyWith(
                                          fontSize: 16.5,
                                          fontWeight: FontWeight.w500,
                                          letterSpacing: -0.32,
                                        ),
                                ),
                              ),
                              const SizedBox(width: 40),
                            ],
                          ),
                        ),
                      ),
                      // Unified Tracker | Bottlenecks ▲ strip
                      Padding(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 16),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              key: const Key('bottleneck_editor_tab_tracker'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _popWith(switchToTracker: true),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Tracker',
                                    style: AppTheme.body.copyWith(
                                      fontFamily: AppTheme.headingFont,
                                      fontSize: 14.5,
                                      height: 1.3,
                                      fontWeight: FontWeight.w400,
                                      color: AppTheme.labelSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  const SizedBox(width: 7, height: 4.5),
                                ],
                              ),
                            ),
                            const SizedBox(width: 24),
                            GestureDetector(
                              key: const Key(
                                  'bottleneck_editor_tab_bottlenecks'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => _popWith(),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'Bottlenecks',
                                    style: AppTheme.body.copyWith(
                                      fontFamily: AppTheme.headingFont,
                                      fontSize: 14.5,
                                      height: 1.3,
                                      fontWeight: FontWeight.w500,
                                      color: AppTheme.labelPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  ZenTriangleIndicator(
                                    color: AppTheme.labelPrimary,
                                    width: 7,
                                    height: 4.5,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: CustomScrollView(
                    physics: const BouncingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: [
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                        sliver: SliverToBoxAdapter(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              // Bottleneck page title
                              TextField(
                                key: const Key('bottleneck_title_input'),
                                controller: _titleCtrl,
                                autofocus: !_isEditing,
                                textCapitalization:
                                    TextCapitalization.sentences,
                                textInputAction: TextInputAction.next,
                                maxLines: null,
                                style: AppBrand.isNow
                                    ? AppTheme.editorialItalic.copyWith(
                                        fontSize: 26,
                                      )
                                    : AppTheme.title2.copyWith(
                                        fontSize: 20,
                                        fontWeight: FontWeight.w500,
                                        letterSpacing: -0.4,
                                        height: 1.28,
                                      ),
                                decoration: InputDecoration(
                                  hintText: 'Untitled bottleneck',
                                  hintStyle: (AppBrand.isNow
                                          ? AppTheme.editorialItalic
                                              .copyWith(fontSize: 26)
                                          : AppTheme.title2.copyWith(
                                              fontSize: 20,
                                              fontWeight: FontWeight.w500,
                                              letterSpacing: -0.4,
                                              height: 1.28,
                                            ))
                                      .copyWith(color: AppTheme.labelSecondary),
                                  border: InputBorder.none,
                                  enabledBorder: InputBorder.none,
                                  focusedBorder: InputBorder.none,
                                  filled: false,
                                  contentPadding: EdgeInsets.zero,
                                ),
                              ),
                              if (widget.existing?.lastEditedBy != null &&
                                  widget.existing!.lastEditedBy!
                                      .trim()
                                      .isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'Last edited by ${widget.existing!.lastEditedBy}',
                                  style: AppTheme.caption1.copyWith(
                                    fontSize: 12,
                                    color: AppTheme.labelSecondary,
                                  ),
                                ),
                              ],

                              // Subtle divider below Title
                              const SizedBox(height: 18),
                              _sectionDivider(),

                              // ========================================================
                              // 2. Focus button underneath Bottleneck title
                              // ========================================================
                              if (_isEditing && widget.canFocus) ...[
                                const SizedBox(height: 14),
                                Align(
                                  alignment: Alignment.centerLeft,
                                  child: ZenPressable(
                                    key: const Key(
                                        'bottleneck_page_focus_button'),
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      _popWith(focusNow: true);
                                    },
                                    pressedScale: 0.96,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            CupertinoIcons.play_fill,
                                            size: 12,
                                            color: AppBrand.isNow
                                                ? AppTheme.nowOrange
                                                : AppTheme.labelPrimary,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            'Focus',
                                            style: AppTheme.headline.copyWith(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w500,
                                              color: AppBrand.isNow
                                                  ? AppTheme.nowOrange
                                                  : AppTheme.labelPrimary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                _sectionDivider(),
                              ],

                              // ========================================================
                              // 3. Notes section with interactive Checkpoints & Photos
                              // ========================================================
                              const SizedBox(height: 20),
                              Text(
                                'Notes',
                                key: const Key('bottleneck_notes_label'),
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 12.5,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              for (int i = 0; i < _noteBlocks.length; i++) ...[
                                if (_noteBlocks[i].isVoice) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: ZenVoiceNotePlayer(
                                      key: Key(
                                          'bottleneck_voice_${_noteBlocks[i].id}'),
                                      path: _noteBlocks[i].audioPath!,
                                      durationSec:
                                          _noteBlocks[i].audioDurationSec,
                                      onDelete: () => _removeVoiceBlock(i),
                                    ),
                                  ),
                                ] else ...[
                                  TextField(
                                    key: i ==
                                            _noteBlocks.indexWhere(
                                                (b) => !b.isVoice)
                                        ? const Key('bottleneck_solution_input')
                                        : Key(
                                            'bottleneck_text_block_${_noteBlocks[i].id}'),
                                    controller: _noteBlocks[i].controller,
                                    focusNode: _noteBlocks[i].focusNode,
                                    minLines: _noteBlocks.length == 1 ? 2 : 1,
                                    maxLines: null,
                                    keyboardType: TextInputType.multiline,
                                    textCapitalization:
                                        TextCapitalization.sentences,
                                    inputFormatters: const [
                                      ZenAutoListTextInputFormatter(),
                                    ],
                                    style: AppTheme.body.copyWith(
                                      fontSize: 17,
                                      height: 1.4,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: i == 0
                                          ? 'Write freely…'
                                          : 'Continue writing…',
                                      hintStyle: AppTheme.body.copyWith(
                                        fontSize: 17,
                                        height: 1.4,
                                        color: AppTheme.labelSecondary,
                                      ),
                                      border: InputBorder.none,
                                      enabledBorder: InputBorder.none,
                                      focusedBorder: InputBorder.none,
                                      filled: false,
                                      isDense: _noteBlocks.length > 1,
                                      contentPadding: EdgeInsets.symmetric(
                                        vertical: _noteBlocks.length > 1 ? 4 : 0,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                              if (_recordingInNotes) ...[
                                const SizedBox(height: 10),
                                ZenVoiceRecorderBar(
                                  onCancel: () {
                                    if (mounted) {
                                      setState(() => _recordingInNotes = false);
                                    }
                                  },
                                  onDone: (res) async {
                                    if (mounted) _insertVoiceNoteInline(res);
                                  },
                                ),
                              ],
                              if (_checkpoints.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                for (int i = 0; i < _checkpoints.length; i++)
                                  _CheckpointEditorRow(
                                    key: Key(
                                        'bottleneck_checkpoint_${_checkpoints[i].id}'),
                                    draft: _checkpoints[i],
                                    onToggle: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _checkpoints[i].isChecked =
                                            !_checkpoints[i].isChecked;
                                      });
                                      unawaited(_flushAutoSave());
                                    },
                                    onRemove: () => _removeCheckpoint(i),
                                  ),
                              ],

                              // Attached photos strip inside Notes
                              if (_photoPaths.isNotEmpty) ...[
                                const SizedBox(height: 14),
                                SizedBox(
                                  height: 76,
                                  child: ListView.separated(
                                    scrollDirection: Axis.horizontal,
                                    itemCount: _photoPaths.length,
                                    separatorBuilder: (_, __) =>
                                        const SizedBox(width: 10),
                                    itemBuilder: (_, idx) {
                                      final path = _photoPaths[idx];
                                      return ZenPressable(
                                        onTap: () => _openPhotoViewer(idx),
                                        pressedScale: 0.96,
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                          child: ZenPhotoImage(
                                            pathOrUrl: path,
                                            width: 96,
                                            height: 76,
                                            fit: BoxFit.cover,
                                          ),
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ],

                              // Inline insert cues (optically aligned with the 22px left rail)
                              const SizedBox(height: 14),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  ZenPressable(
                                    key: const Key(
                                        'bottleneck_insert_checkbox_button'),
                                    onTap: _addCheckpoint,
                                    pressedScale: 0.94,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Icon(
                                            CupertinoIcons.plus,
                                            size: 13,
                                            color: AppTheme.labelSecondary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Checklist',
                                            style:
                                                AppTheme.subheadline.copyWith(
                                              fontSize: 13.5,
                                              height: 1.2,
                                              color: AppTheme.labelSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  ZenPressable(
                                    key: const Key(
                                        'bottleneck_add_photo_button'),
                                    onTap: _pickPhoto,
                                    pressedScale: 0.94,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Icon(
                                            CupertinoIcons.plus,
                                            size: 13,
                                            color: AppTheme.labelSecondary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Photo',
                                            style:
                                                AppTheme.subheadline.copyWith(
                                              fontSize: 13.5,
                                              height: 1.2,
                                              color: AppTheme.labelSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 24),
                                  ZenPressable(
                                    key: const Key(
                                        'bottleneck_add_voice_button'),
                                    onTap: _startVoiceNoteRecording,
                                    pressedScale: 0.94,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        crossAxisAlignment:
                                            CrossAxisAlignment.center,
                                        children: [
                                          Icon(
                                            CupertinoIcons.mic,
                                            size: 13,
                                            color: AppTheme.labelSecondary,
                                          ),
                                          const SizedBox(width: 5),
                                          Text(
                                            'Voice',
                                            style:
                                                AppTheme.subheadline.copyWith(
                                              fontSize: 13.5,
                                              height: 1.2,
                                              color: AppTheme.labelSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),

                              // ========================================================
                              // 4. Deadlines section
                              // ========================================================
                              const SizedBox(height: 22),
                              _sectionDivider(),
                              const SizedBox(height: 20),
                              Text(
                                'Deadlines',
                                style: AppTheme.caption1.copyWith(
                                  fontSize: 12.5,
                                  color: AppTheme.labelSecondary,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: ZenPressable(
                                  key: const Key(
                                      'bottleneck_add_milestone_button'),
                                  onTap: _addMilestone,
                                  pressedScale: 0.96,
                                  child: Padding(
                                    padding:
                                        const EdgeInsets.symmetric(vertical: 4),
                                    child: Text(
                                      '+ Add deadline',
                                      style: AppTheme.headline.copyWith(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w500,
                                        color: AppBrand.isNow
                                            ? AppTheme.nowOrange
                                            : AppTheme.labelPrimary,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (activeMilestones.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                for (int i = 0;
                                    i < activeMilestones.length;
                                    i++) ...[
                                  _MilestoneEditorRow(
                                    key: Key(
                                        'active_deadline_${activeMilestones[i].id}'),
                                    milestone: activeMilestones[i],
                                    dateLabel: _formatDateShort(
                                        activeMilestones[i].dueDateKey),
                                    onChangeDate: () =>
                                        _changeMilestoneDate(activeMilestones[i]),
                                    onToggle: () {
                                      HapticFeedback.selectionClick();
                                      final target = activeMilestones[i];
                                      final idx = _milestones
                                          .indexWhere((m) => m.id == target.id);
                                      if (idx == -1) return;
                                      final nowMs =
                                          DateTime.now().millisecondsSinceEpoch;
                                      setState(() {
                                        _milestones[idx] = target.copyWith(
                                          isCompleted: true,
                                          completedAtMs: nowMs,
                                          updatedAtMs: nowMs,
                                        );
                                      });
                                      unawaited(_flushAutoSave());
                                    },
                                    onRemove: () {
                                      final target = activeMilestones[i];
                                      setState(() {
                                        _milestones.removeWhere(
                                            (m) => m.id == target.id);
                                      });
                                      unawaited(_flushAutoSave());
                                    },
                                  ),
                                  if (i < activeMilestones.length - 1)
                                    const SizedBox(height: 2),
                                ],
                              ],

                              // ========================================================
                              // 5. Completed — ONLY completed deadlines, always at bottom
                              // ========================================================
                              if (completedMilestones.isNotEmpty) ...[
                                const SizedBox(height: 22),
                                _sectionDivider(),
                                const SizedBox(height: 20),
                                Text(
                                  'Completed',
                                  key: const Key('bottleneck_completed_section'),
                                  style: AppTheme.caption1.copyWith(
                                    fontSize: 12.5,
                                    color: AppTheme.labelSecondary,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                for (int i = 0;
                                    i < completedMilestones.length;
                                    i++) ...[
                                  if (i > 0) const SizedBox(height: 14),
                                  Row(
                                    key: Key(
                                      'completed_entry_deadline_${completedMilestones[i].id}',
                                    ),
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 3,
                                          right: 10,
                                        ),
                                        child: Icon(
                                          CupertinoIcons
                                              .check_mark_circled_solid,
                                          size: 16,
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (completedMilestones[i]
                                                .note
                                                .trim()
                                                .isNotEmpty)
                                              Text(
                                                completedMilestones[i].note,
                                                style: AppTheme.body.copyWith(
                                                  fontSize: 15,
                                                  height: 1.4,
                                                  color: AppTheme.labelPrimary
                                                      .withValues(alpha: 0.78),
                                                ),
                                              ),
                                            if (completedMilestones[i]
                                                .hasAudio) ...[
                                              if (completedMilestones[i]
                                                  .note
                                                  .trim()
                                                  .isNotEmpty)
                                                const SizedBox(height: 6),
                                              ZenVoiceNotePlayer(
                                                path: completedMilestones[i]
                                                    .audioPath!,
                                                durationSec:
                                                    completedMilestones[i]
                                                            .audioDurationSec ??
                                                        1,
                                                compact: true,
                                              ),
                                            ],
                                            const SizedBox(height: 3),
                                            Text(
                                              _formatDateShort(
                                                completedMilestones[i]
                                                    .dueDateKey,
                                              ),
                                              style:
                                                  AppTheme.caption2.copyWith(
                                                fontSize: 12,
                                                color: AppTheme.labelTertiary,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ),
                      if (_isEditing)
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: Padding(
                              padding:
                                  const EdgeInsets.fromLTRB(22, 24, 22, 22),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  TextButton(
                                    key: const Key('bottleneck_overcome_button'),
                                    onPressed: _confirmOvercome,
                                    child: Text(
                                      (widget.existing?.isOvercome ?? false)
                                          ? 'Reopen'
                                          : 'Overcome',
                                      style: AppTheme.caption1.copyWith(
                                        fontFamily: AppTheme.headingFont,
                                        fontWeight: FontWeight.w500,
                                        fontSize: 13.5,
                                        color: AppTheme.labelPrimary,
                                      ),
                                    ),
                                  ),
                                  if (widget.canArchive) ...[
                                    const SizedBox(width: 24),
                                    TextButton(
                                      key: const Key(
                                          'bottleneck_archive_button'),
                                      onPressed: _confirmArchive,
                                      child: Text(
                                        'Archive',
                                        style: AppTheme.caption1.copyWith(
                                          fontFamily: AppTheme.headingFont,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 13.5,
                                          color: AppTheme.labelSecondary,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CheckpointEditorRow extends StatelessWidget {
  final _CheckpointDraft draft;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  const _CheckpointEditorRow({
    super.key,
    required this.draft,
    required this.onToggle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.only(right: 11, top: 4, bottom: 4),
              child: Icon(
                draft.isChecked
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
                size: 17,
                color: draft.isChecked
                    ? AppTheme.labelPrimary
                    : AppTheme.labelSecondary,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: draft.controller,
              focusNode: draft.focusNode,
              textCapitalization: TextCapitalization.sentences,
              maxLines: null,
              style: AppTheme.body.copyWith(
                fontSize: 17,
                height: 1.38,
                color: draft.isChecked
                    ? AppTheme.labelSecondary
                    : AppTheme.labelPrimary,
                decoration: draft.isChecked
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
              ),
              decoration: InputDecoration(
                hintText: 'Checkpoint…',
                hintStyle: AppTheme.body.copyWith(
                  fontSize: 17,
                  color: AppTheme.labelTertiary,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 4),
              ),
            ),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onRemove,
            child: Padding(
              padding: const EdgeInsets.all(6),
              child: Icon(
                CupertinoIcons.xmark,
                size: 13,
                color: AppTheme.labelTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MilestoneNoteSheet extends StatefulWidget {
  final String formattedDate;

  const _MilestoneNoteSheet({required this.formattedDate});

  @override
  State<_MilestoneNoteSheet> createState() => _MilestoneNoteSheetState();
}

class _MilestoneNoteSheetState extends State<_MilestoneNoteSheet> {
  late final TextEditingController _noteCtrl;
  bool _recording = false;
  String? _audioPath;
  int? _audioDurationSec;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    if (_recording) {
      unawaited(VoiceNoteService.instance.cancelRecording());
    }
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _startVoice() async {
    HapticFeedback.selectionClick();
    final ok = await VoiceNoteService.instance.startRecording();
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Allow microphone access to record a voice deadline.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }
    setState(() => _recording = true);
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return ZenGlassContainer(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      blurSigma: 26,
      topBorderOnly: true,
      showShadow: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(22, 16, 22, 22 + bottom),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Deadline · ${widget.formattedDate}',
                style: AppBrand.isNow
                    ? AppTheme.editorialItalic.copyWith(fontSize: 22)
                    : AppTheme.title3,
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('milestone_note_input'),
                controller: _noteCtrl,
                autofocus: true,
                minLines: 1,
                maxLines: 6,
                keyboardType: TextInputType.multiline,
                textInputAction: TextInputAction.newline,
                textCapitalization: TextCapitalization.sentences,
                style: AppTheme.body.copyWith(fontSize: 16),
                decoration: const InputDecoration(
                  hintText: 'Write a deadline or record a voice message…',
                ),
              ),
              const SizedBox(height: 12),
              if (_recording)
                ZenVoiceRecorderBar(
                  onCancel: () {
                    if (mounted) setState(() => _recording = false);
                  },
                  onDone: (res) async {
                    if (mounted) {
                      setState(() {
                        _recording = false;
                        _audioPath = res.path;
                        _audioDurationSec = res.durationSec;
                      });
                    }
                  },
                )
              else if (_audioPath != null)
                ZenVoiceNotePlayer(
                  path: _audioPath!,
                  durationSec: _audioDurationSec ?? 1,
                  compact: true,
                  onDelete: () => setState(() {
                    _audioPath = null;
                    _audioDurationSec = null;
                  }),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: ZenPressable(
                    key: const Key('milestone_record_voice_button'),
                    onTap: _startVoice,
                    pressedScale: 0.94,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            CupertinoIcons.mic,
                            size: 14,
                            color: AppTheme.labelSecondary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Add voice message',
                            style: AppTheme.subheadline.copyWith(
                              fontSize: 13.5,
                              color: AppTheme.labelSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(null),
                    child: Text(
                      'Cancel',
                      style: AppTheme.footnote
                          .copyWith(color: AppTheme.labelSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    key: const Key('milestone_confirm_button'),
                    onPressed: _recording
                        ? null
                        : () => Navigator.of(context).pop(
                              _MilestoneDraft(
                                note: _noteCtrl.text.trim(),
                                audioPath: _audioPath,
                                audioDurationSec: _audioDurationSec,
                              ),
                            ),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.labelPrimary,
                      foregroundColor: AppTheme.systemBackground,
                      shape: const StadiumBorder(),
                    ),
                    child: Text(
                      'Add',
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
  }
}

class _MilestoneEditorRow extends StatelessWidget {
  final BottleneckMilestone milestone;
  final String dateLabel;
  final VoidCallback onChangeDate;
  final VoidCallback onToggle;
  final VoidCallback onRemove;

  const _MilestoneEditorRow({
    super.key,
    required this.milestone,
    required this.dateLabel,
    required this.onChangeDate,
    required this.onToggle,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final days = milestone.daysUntilDue();
    final isOverdue = !milestone.isCompleted && days < 0;
    final hasText = milestone.note.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GestureDetector(
            key: Key('deadline_toggle_${milestone.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.only(right: 12, top: 3),
              child: Icon(
                CupertinoIcons.circle,
                size: 19,
                color: AppTheme.labelTertiary,
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (hasText)
                  Text(
                    milestone.note,
                    style: AppTheme.body.copyWith(
                      fontSize: 15.5,
                      color: AppTheme.labelPrimary,
                    ),
                  ),
                if (milestone.hasAudio) ...[
                  if (hasText) const SizedBox(height: 6),
                  ZenVoiceNotePlayer(
                    path: milestone.audioPath!,
                    durationSec: milestone.audioDurationSec ?? 1,
                    compact: true,
                  ),
                ],
                const SizedBox(height: 4),
                ZenPressable(
                  key: Key('deadline_date_${milestone.id}'),
                  onTap: onChangeDate,
                  pressedScale: 0.95,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          CupertinoIcons.calendar,
                          size: 11.5,
                          color: isOverdue
                              ? AppTheme.systemRed
                              : AppTheme.labelTertiary,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '$dateLabel · ${BottleneckMilestone.formatDaysLabel(days)}',
                          style: AppTheme.caption2.copyWith(
                            color: isOverdue
                                ? AppTheme.systemRed
                                : AppTheme.labelTertiary,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            visualDensity: VisualDensity.compact,
            icon: Icon(
              CupertinoIcons.xmark,
              size: 14,
              color: AppTheme.labelTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
