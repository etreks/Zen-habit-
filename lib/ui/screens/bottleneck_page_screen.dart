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
import 'package:habit_chats/ui/widgets/zen_rich_text_controller.dart';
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

enum _NoteBlockType { text, checklist, photo, voice }

class _NoteBlock {
  final String id;
  final _NoteBlockType type;
  final ZenRichTextEditingController? controller;
  final FocusNode? focusNode;
  bool isChecked;
  final String? photoPath;
  final String? audioPath;
  final int audioDurationSec;

  _NoteBlock.text({
    required this.id,
    required String initialText,
  })  : type = _NoteBlockType.text,
        controller = ZenRichTextEditingController(text: initialText),
        focusNode = FocusNode(),
        isChecked = false,
        photoPath = null,
        audioPath = null,
        audioDurationSec = 0;

  _NoteBlock.checklist({
    required this.id,
    required String initialText,
    required this.isChecked,
  })  : type = _NoteBlockType.checklist,
        controller = ZenRichTextEditingController(text: initialText),
        focusNode = FocusNode(),
        photoPath = null,
        audioPath = null,
        audioDurationSec = 0;

  _NoteBlock.photo({
    required this.id,
    required String path,
  })  : type = _NoteBlockType.photo,
        controller = null,
        focusNode = null,
        isChecked = false,
        photoPath = path,
        audioPath = null,
        audioDurationSec = 0;

  _NoteBlock.voice({
    required this.id,
    required String path,
    required int durationSec,
  })  : type = _NoteBlockType.voice,
        controller = null,
        focusNode = null,
        isChecked = false,
        photoPath = null,
        audioPath = path,
        audioDurationSec = durationSec;

  bool get isText => type == _NoteBlockType.text;
  bool get isChecklist => type == _NoteBlockType.checklist;
  bool get isPhoto => type == _NoteBlockType.photo;
  bool get isVoice => type == _NoteBlockType.voice;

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
  late final List<BottleneckMilestone> _milestones;
  String? _activeBlockId;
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
        _activeBlockId = block.id;
      }
    });
    return block;
  }

  _NoteBlock _createChecklistBlock(String initialText, bool isChecked) {
    final block = _NoteBlock.checklist(
      id: _uuid.v4(),
      initialText: initialText,
      isChecked: isChecked,
    );
    block.controller!.addListener(_scheduleAutoSave);
    block.focusNode!.addListener(() {
      if (block.focusNode!.hasFocus) {
        _activeBlockId = block.id;
      }
    });
    return block;
  }

  List<String> _collectPhotoPaths() {
    final paths = <String>[];
    for (final b in _noteBlocks) {
      if (b.isPhoto && b.photoPath != null && b.photoPath!.trim().isNotEmpty) {
        paths.add(b.photoPath!.trim());
      }
    }
    return paths;
  }

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.existing?.title ?? '');
    _noteBlocks = <_NoteBlock>[];

    // Parse solutionNotes into interleaved text, checklist, photo, and voice blocks
    // in exact top-to-bottom order.
    final buffer = <String>[];
    final seenInlinePhotos = <String>{};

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
          flushTextBuffer();
          _noteBlocks.add(_createChecklistBlock(trimmed.substring(4), false));
          continue;
        }
        if (trimmed.startsWith('[x] ') || trimmed.startsWith('[X] ')) {
          flushTextBuffer();
          _noteBlocks.add(_createChecklistBlock(trimmed.substring(4), true));
          continue;
        }
        final photo = BottleneckPhotoMarker.tryParseLine(line);
        if (photo != null) {
          flushTextBuffer();
          seenInlinePhotos.add(photo.path);
          _noteBlocks.add(_NoteBlock.photo(id: _uuid.v4(), path: photo.path));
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

    // Preserve any legacy attached photos that weren't yet encoded inline.
    for (final p in widget.existing?.photoPaths ?? const <String>[]) {
      final clean = p.trim();
      if (clean.isEmpty || seenInlinePhotos.contains(clean)) continue;
      seenInlinePhotos.add(clean);
      _noteBlocks.add(_NoteBlock.photo(id: _uuid.v4(), path: clean));
    }

    // Ensure an editable text block always exists at the bottom so users can write
    // freely underneath checklists, photos, and voice notes.
    if (_noteBlocks.isEmpty || !_noteBlocks.last.isText) {
      _noteBlocks.add(_createTextBlock(''));
    }
    _activeBlockId = _noteBlocks
        .firstWhere((b) => b.isText, orElse: () => _noteBlocks.last)
        .id;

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
    _titleCtrl.dispose();
    super.dispose();
  }

  String _currentSignature() {
    return jsonEncode({
      't': _titleCtrl.text.trim(),
      'n': _serializeNotes(),
      'p': _collectPhotoPaths(),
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
      final photos = _collectPhotoPaths();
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
      switch (b.type) {
        case _NoteBlockType.text:
          final t = b.controller!.text.trim();
          if (t.isNotEmpty) parts.add(t);
          break;
        case _NoteBlockType.checklist:
          final t = b.controller!.text.trim();
          if (t.isNotEmpty) {
            parts.add('${b.isChecked ? '[x]' : '[ ]'} $t');
          }
          break;
        case _NoteBlockType.photo:
          if (b.photoPath != null && b.photoPath!.trim().isNotEmpty) {
            parts.add(BottleneckPhotoMarker.encode(b.photoPath!));
          }
          break;
        case _NoteBlockType.voice:
          if (b.audioPath != null && b.audioPath!.trim().isNotEmpty) {
            parts.add(
              BottleneckVoiceMarker.encode(b.audioDurationSec, b.audioPath!),
            );
          }
          break;
      }
    }
    return parts.join('\n');
  }

  /// Inserts one or more blocks right where the user's cursor currently sits
  /// (splitting the active text block around it so writing can continue above
  /// and below checklists, photos, and voice notes).
  void _insertBlocksAtCursor(
    List<_NoteBlock> newBlocks, {
    bool focusFirstNew = false,
  }) {
    if (newBlocks.isEmpty) return;

    int idx = _noteBlocks.indexWhere(
      (b) => (b.isText || b.isChecklist) && b.id == _activeBlockId,
    );
    if (idx == -1) {
      idx = _noteBlocks.lastIndexWhere((b) => b.isText);
    }

    _NoteBlock? blockToFocus;

    setState(() {
      if (idx == -1) {
        _noteBlocks.addAll(newBlocks);
        final tail = _createTextBlock('');
        _noteBlocks.add(tail);
        blockToFocus = focusFirstNew ? newBlocks.first : tail;
      } else {
        final target = _noteBlocks[idx];
        if (target.isText) {
          final ctrl = target.controller!;
          final full = ctrl.text;
          final sel = ctrl.selection;
          final cursor = sel.isValid &&
                  sel.baseOffset >= 0 &&
                  sel.baseOffset <= full.length
              ? sel.baseOffset
              : full.length;
          final before = full.substring(0, cursor).trimRight();
          final after = full.substring(cursor).trimLeft();

          if (before.isEmpty && after.isEmpty) {
            // Insert directly before the empty text block so typing continues below
            _noteBlocks.insertAll(idx, newBlocks);
            blockToFocus = focusFirstNew ? newBlocks.first : target;
          } else {
            ctrl.text = before;
            _noteBlocks.insertAll(idx + 1, newBlocks);
            final afterIdx = idx + 1 + newBlocks.length;
            if (after.isNotEmpty ||
                afterIdx >= _noteBlocks.length ||
                !_noteBlocks[afterIdx].isText) {
              final trailing = _createTextBlock(after);
              _noteBlocks.insert(afterIdx, trailing);
              blockToFocus = focusFirstNew ? newBlocks.first : trailing;
            } else {
              blockToFocus =
                  focusFirstNew ? newBlocks.first : _noteBlocks[afterIdx];
            }
          }
        } else {
          // Active block is a checklist row -> insert immediately after it
          final insertAt = idx + 1;
          _noteBlocks.insertAll(insertAt, newBlocks);
          if (!_noteBlocks.last.isText) {
            _noteBlocks.add(_createTextBlock(''));
          }
          blockToFocus = focusFirstNew
              ? newBlocks.first
              : _noteBlocks.lastWhere((b) => b.isText);
        }
      }

      if (_noteBlocks.isEmpty || !_noteBlocks.last.isText) {
        _noteBlocks.add(_createTextBlock(''));
      }
      _activeBlockId = blockToFocus?.id ?? _noteBlocks.last.id;
    });

    unawaited(_flushAutoSave());
    if (blockToFocus?.focusNode != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) blockToFocus!.focusNode!.requestFocus();
      });
    }
  }

  void _removeBlockAt(int index) {
    if (index < 0 || index >= _noteBlocks.length) return;
    final removed = _noteBlocks.removeAt(index);
    removed.controller?.removeListener(_scheduleAutoSave);
    removed.dispose();

    // Seamlessly merge adjacent text blocks when a non-text block between them is removed
    if (index > 0 &&
        index < _noteBlocks.length &&
        _noteBlocks[index - 1].isText &&
        _noteBlocks[index].isText) {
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

    if (_noteBlocks.isEmpty || !_noteBlocks.last.isText) {
      _noteBlocks.add(_createTextBlock(''));
    }
    setState(() {});
    unawaited(_flushAutoSave());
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
    setState(() => _recordingInNotes = false);
    final voiceBlock = _NoteBlock.voice(
      id: _uuid.v4(),
      path: res.path,
      durationSec: res.durationSec,
    );
    _insertBlocksAtCursor([voiceBlock], focusFirstNew: false);
  }

  void _addCheckpoint() {
    HapticFeedback.selectionClick();
    final checklistBlock = _createChecklistBlock('', false);
    _insertBlocksAtCursor([checklistBlock], focusFirstNew: true);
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
      final photoBlocks = paths
          .map((p) => _NoteBlock.photo(id: _uuid.v4(), path: p))
          .toList(growable: false);
      _insertBlocksAtCursor(photoBlocks, focusFirstNew: false);
    }
  }

  void _openPhotoViewerForBlock(String blockId, String path) {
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
                        if (mounted) {
                          final idx = _noteBlocks
                              .indexWhere((b) => b.id == blockId);
                          if (idx != -1) _removeBlockAt(idx);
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
        photoPaths: _collectPhotoPaths(),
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
                                      onDelete: () => _removeBlockAt(i),
                                    ),
                                  ),
                                ] else if (_noteBlocks[i].isPhoto) ...[
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 8,
                                    ),
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      child: ZenPressable(
                                        key: Key(
                                            'bottleneck_photo_${_noteBlocks[i].id}'),
                                        onTap: () => _openPhotoViewerForBlock(
                                          _noteBlocks[i].id,
                                          _noteBlocks[i].photoPath!,
                                        ),
                                        pressedScale: 0.97,
                                        child: ClipRRect(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          child: ConstrainedBox(
                                            constraints: const BoxConstraints(
                                              maxWidth: 260,
                                              maxHeight: 200,
                                            ),
                                            child: ZenPhotoImage(
                                              pathOrUrl:
                                                  _noteBlocks[i].photoPath!,
                                              fit: BoxFit.cover,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ] else if (_noteBlocks[i].isChecklist) ...[
                                  _ChecklistBlockRow(
                                    key: Key(
                                        'bottleneck_checkpoint_${_noteBlocks[i].id}'),
                                    block: _noteBlocks[i],
                                    onToggle: () {
                                      HapticFeedback.selectionClick();
                                      setState(() {
                                        _noteBlocks[i].isChecked =
                                            !_noteBlocks[i].isChecked;
                                      });
                                      unawaited(_flushAutoSave());
                                    },
                                    onSaveDone: () {
                                      HapticFeedback.selectionClick();
                                      _noteBlocks[i].focusNode?.unfocus();
                                      unawaited(_flushAutoSave());
                                    },
                                    onRemove: () => _removeBlockAt(i),
                                  ),
                                ] else ...[
                                  TextField(
                                    key: i ==
                                            _noteBlocks
                                                .indexWhere((b) => b.isText)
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
                                  const EdgeInsets.fromLTRB(22, 28, 22, 24),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      key: const Key(
                                          'bottleneck_overcome_button'),
                                      onPressed: _confirmOvercome,
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: AppTheme.isDark
                                            ? const Color(0xFF1A1A1C)
                                            : const Color(0xFFEBEBE8),
                                        foregroundColor: AppTheme.labelPrimary,
                                        side: BorderSide(
                                          color: AppTheme.isDark
                                              ? Colors.white
                                                  .withValues(alpha: 0.12)
                                              : Colors.black
                                                  .withValues(alpha: 0.10),
                                          width: 0.8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 13,
                                        ),
                                        shape: const StadiumBorder(),
                                      ),
                                      child: Text(
                                        (widget.existing?.isOvercome ?? false)
                                            ? 'Reopen'
                                            : 'Overcome',
                                        style: AppTheme.headline.copyWith(
                                          fontFamily: AppTheme.headingFont,
                                          fontWeight: FontWeight.w500,
                                          fontSize: 14.5,
                                          color: AppTheme.labelPrimary,
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (widget.canArchive) ...[
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: OutlinedButton(
                                        key: const Key(
                                            'bottleneck_archive_button'),
                                        onPressed: _confirmArchive,
                                        style: OutlinedButton.styleFrom(
                                          backgroundColor: AppTheme.isDark
                                              ? const Color(0xFF1A1A1C)
                                              : const Color(0xFFEBEBE8),
                                          foregroundColor:
                                              AppTheme.labelPrimary,
                                          side: BorderSide(
                                            color: AppTheme.isDark
                                                ? Colors.white
                                                    .withValues(alpha: 0.12)
                                                : Colors.black
                                                    .withValues(alpha: 0.10),
                                            width: 0.8,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 13,
                                          ),
                                          shape: const StadiumBorder(),
                                        ),
                                        child: Text(
                                          'Archive',
                                          style: AppTheme.headline.copyWith(
                                            fontFamily: AppTheme.headingFont,
                                            fontWeight: FontWeight.w500,
                                            fontSize: 14.5,
                                            color: AppTheme.labelPrimary,
                                          ),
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

class _ChecklistBlockRow extends StatefulWidget {
  final _NoteBlock block;
  final VoidCallback onToggle;
  final VoidCallback onSaveDone;
  final VoidCallback onRemove;

  const _ChecklistBlockRow({
    super.key,
    required this.block,
    required this.onToggle,
    required this.onSaveDone,
    required this.onRemove,
  });

  @override
  State<_ChecklistBlockRow> createState() => _ChecklistBlockRowState();
}

class _ChecklistBlockRowState extends State<_ChecklistBlockRow> {
  bool _hasFocus = false;

  void _onFocusChanged() {
    final next = widget.block.focusNode?.hasFocus ?? false;
    if (next != _hasFocus && mounted) {
      setState(() => _hasFocus = next);
    }
  }

  @override
  void initState() {
    super.initState();
    _hasFocus = widget.block.focusNode?.hasFocus ?? false;
    widget.block.focusNode?.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(covariant _ChecklistBlockRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.block.focusNode != widget.block.focusNode) {
      oldWidget.block.focusNode?.removeListener(_onFocusChanged);
      _hasFocus = widget.block.focusNode?.hasFocus ?? false;
      widget.block.focusNode?.addListener(_onFocusChanged);
    }
  }

  @override
  void dispose() {
    widget.block.focusNode?.removeListener(_onFocusChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.block;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onToggle,
            child: Padding(
              padding: const EdgeInsets.only(right: 11, top: 4, bottom: 4),
              child: Icon(
                b.isChecked
                    ? CupertinoIcons.check_mark_circled_solid
                    : CupertinoIcons.circle,
                size: 17,
                color: b.isChecked
                    ? AppTheme.labelPrimary
                    : AppTheme.labelSecondary,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: b.controller,
              focusNode: b.focusNode,
              textCapitalization: TextCapitalization.sentences,
              maxLines: null,
              style: AppTheme.body.copyWith(
                fontSize: 17,
                height: 1.38,
                color: b.isChecked
                    ? AppTheme.labelSecondary
                    : AppTheme.labelPrimary,
                decoration: b.isChecked
                    ? TextDecoration.lineThrough
                    : TextDecoration.none,
              ),
              decoration: InputDecoration(
                hintText: 'Checklist item…',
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
          if (_hasFocus)
            GestureDetector(
              key: Key('checklist_save_${b.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onSaveDone,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  CupertinoIcons.checkmark,
                  size: 16,
                  color: AppTheme.labelPrimary,
                ),
              ),
            )
          else
            GestureDetector(
              key: Key('checklist_remove_${b.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: widget.onRemove,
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
