import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:habit_chats/core/app_theme.dart';
import 'package:habit_chats/core/calendar_colors.dart';
import 'package:habit_chats/data/database/app_database.dart';
import 'package:habit_chats/data/database/default_habits.dart';
import 'package:habit_chats/data/services/notification_service.dart';
import 'package:habit_chats/data/services/zen_account_service.dart';
import 'package:habit_chats/ui/widgets/galerie_chroma_widgets.dart';
import 'package:habit_chats/ui/widgets/zen_glass.dart';

class ChatEditorResult {
  final bool saved;
  final bool deleted;
  final String? habitId;

  const ChatEditorResult({
    this.saved = false,
    this.deleted = false,
    this.habitId,
  });
}

/// Version 5 (Galerie Chroma) bottom sheet to create, customize, or delete any focus chat.
Future<ChatEditorResult?> showChatEditorSheet({
  required BuildContext context,
  required AppDatabase db,
  Habit? existingHabit,
}) {
  return showModalBottomSheet<ChatEditorResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.24),
    builder: (ctx) => _ChatEditorSheetBody(
      db: db,
      existingHabit: existingHabit,
    ),
  );
}

class _ChatEditorSheetBody extends StatefulWidget {
  final AppDatabase db;
  final Habit? existingHabit;

  const _ChatEditorSheetBody({
    required this.db,
    this.existingHabit,
  });

  @override
  State<_ChatEditorSheetBody> createState() => _ChatEditorSheetBodyState();
}

class _ChatEditorSheetBodyState extends State<_ChatEditorSheetBody> {
  static const List<int> _goalOptions = [30, 45, 60, 90, 120, 180];

  late final TextEditingController _nameController;
  late final TextEditingController _bioController;
  late final TextEditingController _customGoalController;
  late String _selectedColorId;
  late int _selectedGoal;
  late ChatTimerStyle _selectedStyle;
  final bool _timerStyleTouched = false;
  bool _usingCustomGoal = false;
  bool _isObsession = false;
  bool _saving = false;
  String? _error;

  bool get _isEditing => widget.existingHabit != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingHabit;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _bioController = TextEditingController(text: existing?.purpose ?? '');
    _selectedColorId = existing?.calendarColorId ?? GoogleCalendarColors.v5Palette[0].id;
    _selectedGoal = existing?.goal ?? 60;
    _usingCustomGoal = !_goalOptions.contains(_selectedGoal);
    _customGoalController = TextEditingController(text: _selectedGoal.toString());
    final detected = existing != null
        ? DefaultHabits.detectTimerStyle(
            DefaultHabits.decodePresets(existing.presetsJson),
          )
        : ChatTimerStyle.flexible;
    _selectedStyle = detected == ChatTimerStyle.deep
        ? ChatTimerStyle.deep
        : ChatTimerStyle.flexible;

    widget.db.getTopLevelHabits().then((habits) {
      if (!mounted) return;
      final occupied = <String>{
        for (final h in habits)
          if (h.id != existing?.id) h.calendarColorId,
      };
      if (!_isEditing && occupied.contains(_selectedColorId)) {
        for (final opt in GoogleCalendarColors.v5Palette) {
          if (!occupied.contains(opt.id)) {
            setState(() => _selectedColorId = opt.id);
            break;
          }
        }
      }
    });

    if (existing != null) {
      widget.db.getObsessionHabitId().then((id) {
        if (mounted && id == existing.id) {
          setState(() => _isObsession = true);
        }
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _bioController.dispose();
    _customGoalController.dispose();
    super.dispose();
  }

  String _formatGoalLabel(int minutes) {
    if (minutes >= 60) {
      final h = minutes ~/ 60;
      final m = minutes % 60;
      return m == 0 ? '${h}h' : '${h}h ${m}m';
    }
    return '${minutes}m';
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Give this chat a name.');
      return;
    }

    if (_usingCustomGoal) {
      final customMins = int.tryParse(_customGoalController.text.trim());
      if (customMins == null || customMins < 5 || customMins > 480) {
        setState(
          () => _error = 'Enter a daily goal between 5 and 480 minutes.',
        );
        return;
      }
      _selectedGoal = customMins;
    }

    final bio = _bioController.text.trim();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      if (_isEditing) {
        final habit = widget.existingHabit!;
        final updatedPresets = (habit.type == 'timed' && _timerStyleTouched)
            ? DefaultHabits.presetsForStyle(
                _selectedStyle,
                goal: _selectedGoal,
              )
            : null;
        await widget.db.updateHabitDetails(
          id: habit.id,
          name: name,
          purpose: bio,
          goal: _selectedGoal,
          defaultSessionTitle: name,
          calendarColorId: _selectedColorId,
          presets: updatedPresets,
        );
        final currentObs = await widget.db.getObsessionHabitId();
        if (_isObsession) {
          await widget.db.setObsessionHabitId(habit.id);
        } else if (currentObs == habit.id) {
          await widget.db.setObsessionHabitId(null);
        }
        if (mounted) {
          Navigator.of(context).pop(
            ChatEditorResult(saved: true, habitId: habit.id),
          );
        }
      } else {
        final presets = DefaultHabits.presetsForStyle(
          _selectedStyle,
          goal: _selectedGoal,
        );
        final created = await widget.db.createCustomHabit(
          name: name,
          purpose: bio,
          calendarColorId: _selectedColorId,
          goal: _selectedGoal,
          presets: presets,
        );
        if (_isObsession) {
          await widget.db.setObsessionHabitId(created.id);
        }
        if (mounted) {
          Navigator.of(context).pop(
            ChatEditorResult(saved: true, habitId: created.id),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Could not save chat.';
        });
      }
    }
  }

  Future<void> _confirmDelete() async {
    final habit = widget.existingHabit;
    if (habit == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.systemBackground,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text('Delete "${habit.name}"?', style: AppTheme.title3),
        content: Text(
          'This removes the chat along with its local sessions and bottlenecks.',
          style: AppTheme.footnote.copyWith(height: 1.45),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(
              'Cancel',
              style: AppTheme.buttonText.copyWith(color: AppTheme.labelSecondary),
            ),
          ),
          ChromaPillButton(
            key: const Key('confirm_delete_chat_button'),
            backgroundColor: AppTheme.chromaDanger,
            onTap: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Delete',
              style: AppTheme.buttonText.copyWith(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      if (!mounted) return;
      setState(() => _saving = true);
      final active = await widget.db.getActiveOrKeepGoingSession(habit.id);
      if (active != null) {
        await NotificationService.instance.cancelSessionNotification(active.id);
      }
      await widget.db.deleteCustomHabit(habit.id);
      await ZenAccountService(db: widget.db).recordDeletedChatId(habit.id);
      if (mounted) {
        Navigator.of(context).pop(
          ChatEditorResult(deleted: true, habitId: habit.id),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final palette = GoogleCalendarColors.v5Palette;
    final ac = AppTheme.autocorrectEnabled;

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.systemBackground,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(24, 14, 24, 24 + bottomInset),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 34,
                  height: 3.5,
                  decoration: BoxDecoration(
                    color: const Color(0x2009090B),
                    borderRadius: BorderRadius.circular(100),
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Editorial Italic Title input
              TextField(
                key: const Key('chat_editor_name_input'),
                controller: _nameController,
                autofocus: !_isEditing,
                autocorrect: ac,
                enableSuggestions: ac,
                textCapitalization: TextCapitalization.sentences,
                style: AppTheme.editorialItalic.copyWith(
                  fontSize: 30,
                  height: 1.12,
                ),
                decoration: InputDecoration(
                  hintText: 'Chat title',
                  hintStyle: AppTheme.editorialItalic.copyWith(
                    fontSize: 30,
                    height: 1.12,
                    color: AppTheme.labelTertiary,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  contentPadding: EdgeInsets.zero,
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 6),
                Text(
                  _error!,
                  style: AppTheme.caption1.copyWith(color: AppTheme.chromaDanger),
                ),
              ],

              const SizedBox(height: 16),

              // Daily goal pills (30m, 45m, 1h, 1h 30m, 2h, 3h + Custom)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final mins in _goalOptions)
                    ChromaPillButton(
                      key: Key('chat_goal_$mins'),
                      solid: !_usingCustomGoal && _selectedGoal == mins,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() {
                          _selectedGoal = mins;
                          _usingCustomGoal = false;
                          _customGoalController.text = mins.toString();
                          _error = null;
                        });
                      },
                      child: Text(
                        _formatGoalLabel(mins),
                        style: const TextStyle(
                          fontFeatures: [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ChromaPillButton(
                    key: const Key('chat_goal_custom'),
                    solid: _usingCustomGoal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _usingCustomGoal = true;
                        if (_customGoalController.text.trim().isEmpty) {
                          _customGoalController.text = _selectedGoal.toString();
                        }
                      });
                    },
                    child: Text(
                      _usingCustomGoal
                          ? 'Custom · ${_formatGoalLabel(_selectedGoal)}'
                          : 'Custom',
                    ),
                  ),
                ],
              ),

              if (_usingCustomGoal) ...[
                const SizedBox(height: 12),
                TextField(
                  key: const Key('chat_goal_custom_input'),
                  controller: _customGoalController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  style: AppTheme.body.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Daily minutes (5–480)',
                  ),
                  onChanged: (val) {
                    final parsed = int.tryParse(val.trim());
                    if (parsed != null && parsed >= 5 && parsed <= 480) {
                      setState(() => _selectedGoal = parsed);
                    }
                  },
                ),
              ],

              const SizedBox(height: 20),

              // 12 Vivid Curated Bauhaus Color Squares (6×2 grid)
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: palette.map((opt) {
                  final selected = opt.id == _selectedColorId;
                  return Tooltip(
                    message: opt.name,
                    child: ZenPressable(
                      key: Key('chat_color_${opt.id}'),
                      pressedScale: 0.92,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedColorId = opt.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 36,
                        height: 36,
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          border: selected
                              ? Border.all(
                                  color: AppTheme.labelPrimary,
                                  width: 2,
                                )
                              : null,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: opt.color,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 18),

              // Optional subtle description + pin toggle
              TextField(
                key: const Key('chat_editor_bio_input'),
                controller: _bioController,
                autocorrect: ac,
                enableSuggestions: ac,
                textCapitalization: TextCapitalization.sentences,
                minLines: 1,
                maxLines: 2,
                style: AppTheme.focusNote.copyWith(color: AppTheme.labelPrimary),
                decoration: InputDecoration(
                  hintText: 'Short note (optional)…',
                  hintStyle: AppTheme.focusNote.copyWith(
                    color: AppTheme.labelTertiary,
                  ),
                  filled: true,
                  fillColor: AppTheme.pillFill,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),

              const SizedBox(height: 14),

              // Pin chat toggle
              GestureDetector(
                key: const Key('chat_obsession_toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _isObsession = !_isObsession);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pin to top of Home',
                          style: AppTheme.body.copyWith(fontSize: 15),
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: 44,
                        height: 25,
                        padding: const EdgeInsets.all(2.5),
                        decoration: BoxDecoration(
                          color: _isObsession
                              ? AppTheme.labelPrimary
                              : AppTheme.pillHover,
                          borderRadius: BorderRadius.circular(100),
                        ),
                        alignment: _isObsession
                            ? Alignment.centerRight
                            : Alignment.centerLeft,
                        child: Container(
                          width: 20,
                          height: 20,
                          decoration: const BoxDecoration(
                            color: Colors.white,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // Bottom Action Row: Delete (when editing) + Save / Create
              Row(
                children: [
                  if (_isEditing) ...[
                    ChromaPillButton(
                      key: const Key('chat_editor_delete_button'),
                      danger: true,
                      minHeight: 46,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                      onTap: _saving ? null : _confirmDelete,
                      child: const Text('Delete'),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    child: ChromaPillButton(
                      key: const Key('chat_editor_save_button'),
                      solid: true,
                      minHeight: 46,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      onTap: _saving ? null : _save,
                      child: Text(_isEditing ? 'Save' : 'Create'),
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
